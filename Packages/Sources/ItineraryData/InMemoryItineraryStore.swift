import CoreModel
import Foundation
import ItineraryDomain
import Sync
import TripDomain

/// In-memory days and places; place writes go through the placeholder outbox. ponytail: placeholder until GRDB.
actor InMemoryItineraryStore: ItineraryRepository, TripDaysRepository {
    private let days = Broadcast(ItinerarySeed.days())
    private let places = Broadcast(ItinerarySeed.places())
    private let outbox: PlaceholderOutbox

    init(outbox: PlaceholderOutbox) { self.outbox = outbox }

    nonisolated func observeDays(_ tripId: TripID) -> AsyncStream<[TripDay]> {
        days.stream().mapStream { $0[tripId] ?? [] }.removeDuplicates()
    }

    nonisolated func observePlaces(_ tripId: TripID) -> AsyncStream<[Place]> {
        // TODO(api): getItinerary + delta pull (getTripChanges); sync badges come from pending_mutations.
        combineLatest(places.stream(), outbox.observeEntityStatuses()).mapStream { all, statuses in
            all.filter { $0.tripId == tripId }.map { place in
                var copy = place
                copy.syncStatus = statuses[place.id.rawValue]?.status ?? .synced
                return copy
            }
        }
        .removeDuplicates()
    }

    func savePlace(_ tripId: TripID, id: PlaceID?, draft: PlaceDraft, createdBy: MemberID) async throws -> Place {
        // TODO(api): createPlace / updatePlace via the outbox
        let saved = places.update { list -> Place in
            let existing = id.flatMap { id in list.firstIndex { $0.id == id } }
            let position = (list.filter { $0.tripId == tripId && $0.dayId == draft.dayId }.map(\.position).max() ?? -1) + 1
            var place = existing.map { list[$0] } ?? Place(
                id: .make(), tripId: tripId, dayId: draft.dayId, position: position, name: draft.name,
                createdBy: createdBy, createdAt: Date()
            )
            place.dayId = draft.dayId
            place.kind = draft.kind
            place.name = draft.name
            place.note = draft.note.isEmpty ? nil : draft.note
            place.url = URL(string: draft.urlText.trimmingCharacters(in: .whitespaces))
            place.category = draft.category
            place.address = draft.address.isEmpty ? nil : draft.address
            place.startMinute = draft.startMinute
            place.durationMinutes = draft.durationMinutes
            place.estimatedCosts = draft.estimatedCosts
            if existing == nil { place.fromWishlist = draft.dayId == nil }
            if let existing { list[existing] = place } else { list.append(place) }
            return place
        }
        outbox.enqueue(tripId: tripId, entity: .place, entityId: saved.id.rawValue, label: saved.name,
                       operation: id == nil ? .create : .update)
        return saved
    }

    func deletePlace(_ id: PlaceID) async throws {
        // TODO(api): deletePlace via the outbox
        let removed = places.update { list -> Place? in
            guard let index = list.firstIndex(where: { $0.id == id }) else { return nil }
            return list.remove(at: index)
        }
        if let removed {
            outbox.enqueue(tripId: removed.tripId, entity: .place, entityId: id.rawValue, label: removed.name, operation: .delete)
        }
    }

    func movePlace(_ id: PlaceID, to dayId: DayID?, startMinute: Int?) async throws {
        // TODO(api): updatePlace (day_id, planned_start_time, position) via the outbox
        let moved = places.update { list -> Place? in
            guard let index = list.firstIndex(where: { $0.id == id }) else { return nil }
            list[index].dayId = dayId
            list[index].startMinute = startMinute
            return list[index]
        }
        if let moved {
            outbox.enqueue(tripId: moved.tripId, entity: .place, entityId: id.rawValue, label: moved.name, operation: .update)
        }
    }

    func schedule(_ ids: [PlaceID], to dayId: DayID) async throws {
        // TODO(api): updatePlace for each id, one local transaction + one outbox row each
        let moved = places.update { list -> [Place] in
            var result: [Place] = []
            // A place with a start time lands on the timeline at that time; without one, in "Chưa xếp giờ".
            for index in list.indices where ids.contains(list[index].id) {
                list[index].dayId = dayId
                result.append(list[index])
            }
            return result
        }
        for place in moved {
            outbox.enqueue(tripId: place.tripId, entity: .place, entityId: place.id.rawValue, label: place.name, operation: .update)
        }
    }

    func setVote(_ id: PlaceID, member: MemberID, isOn: Bool) async throws {
        // TODO(api): votePlace / unvotePlace via the outbox
        let place = places.update { list -> Place? in
            guard let index = list.firstIndex(where: { $0.id == id }) else { return nil }
            list[index].voterIds.removeAll { $0 == member }
            if isOn { list[index].voterIds.append(member) }
            return list[index]
        }
        if let place {
            outbox.enqueue(tripId: place.tripId, entity: .placeVote, entityId: "\(id.rawValue)#vote", label: place.name, operation: .update)
        }
    }

    func addDay(_ tripId: TripID) async throws {
        // TODO(api): addTripDay
        await simulatedLatency()
        days.update { all in
            var list = all[tripId] ?? []
            let date = (list.last?.date ?? PlaceholderSeed.today).adding(days: list.isEmpty ? 0 : 1)
            list.append(TripDay(id: .make(), tripId: tripId, date: date, index: list.count + 1))
            all[tripId] = list
        }
    }

    // MARK: TripDaysRepository

    func placeCountsByDay(_ tripId: TripID) async -> [Int] {
        let all = places.current
        return (days.current[tripId] ?? []).sorted { $0.index < $1.index }.map { day in
            all.filter { $0.dayId == day.id && $0.kind == .place }.count
        }
    }

    func applyDates(_ tripId: TripID, start: LocalDate?, end: LocalDate?) async throws -> [String] {
        // TODO(api): done by updateTrip / createTrip on the server (days follow their order, FR-MAP-01).
        let current = (days.current[tripId] ?? []).sorted { $0.index < $1.index }
        let count = TripRules.dayCount(start: start, end: end, current: current.count)
        let kept: [TripDay] = (0..<count).map { offset in
            let old = offset < current.count ? current[offset] : nil
            return TripDay(id: old?.id ?? .make(), tripId: tripId, date: (start ?? PlaceholderSeed.today).adding(days: offset),
                           index: offset + 1, title: old?.title, note: old?.note)
        }
        days.update { $0[tripId] = kept }
        let dropped = Set(current.dropFirst(count).map(\.id))
        let lastDay = kept.last?.id
        let moved = places.update { list -> [Place] in
            var result: [Place] = []
            var position = (list.filter { $0.tripId == tripId && $0.isWishlist }.map(\.position).max() ?? -1) + 1
            for index in list.indices where list[index].tripId == tripId {
                let day = list[index].dayId
                if list[index].kind == .budgetItem {
                    // Budget items follow the last day; no days (dates removed) ⇒ no day, still in the trip total;
                    // back on the last day once the trip has dates again.
                    guard day.map(dropped.contains) ?? (lastDay != nil) else { continue }
                    list[index].dayId = lastDay
                    result.append(list[index])
                } else if let day, dropped.contains(day) {
                    // Start time, duration and costs stay; the place waits in the Wishlist.
                    list[index].dayId = nil
                    list[index].position = position
                    position += 1
                    result.append(list[index])
                }
            }
            return result
        }
        for place in moved {
            outbox.enqueue(tripId: place.tripId, entity: .place, entityId: place.id.rawValue, label: place.name, operation: .update)
        }
        return moved.filter { $0.kind == .place }.map(\.name)
    }
}

public func makeItineraryRepository(outbox: PlaceholderOutbox) -> any ItineraryRepository & TripDaysRepository {
    InMemoryItineraryStore(outbox: outbox)
}
