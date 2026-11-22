import CoreModel
import Foundation

/// In-memory stand-in for `pending_mutations` + SyncEngine. New writes are "sent" after a short delay unless
/// the trip is paused by a rejected head. `<D>Data` modules call `enqueue` and read `observeEntityStatuses`.
/// ponytail: no network, no retry/backoff; replace with the GRDB outbox + sender (MOBILE §2.1).
public final class PlaceholderOutbox: SyncRepository {
    private let items: Broadcast<[SyncItem]>
    private let sendDelayNanoseconds: UInt64

    public init(seed: [SyncItem] = PlaceholderOutbox.sampleItems, sendDelayMilliseconds: UInt64 = 2_500) {
        items = Broadcast(seed)
        sendDelayNanoseconds = sendDelayMilliseconds * 1_000_000
    }

    // MARK: Data-module API

    @discardableResult
    public func enqueue(
        tripId: TripID, entity: SyncEntity, entityId: String, label: String, operation: SyncOperation
    ) -> MutationID {
        let item = SyncItem(
            id: .make(), tripId: tripId, entity: entity, entityId: entityId, label: label,
            operation: operation, status: .queued, clientAt: Date()
        )
        items.update { $0.append(item) }
        scheduleSend(tripId: tripId)
        return item.id
    }

    /// entityId → state, for the per-row badges of every entity that still has a mutation.
    public func observeEntityStatuses() -> AsyncStream<[String: EntitySyncState]> {
        items.stream().mapStream { items in
            var map: [String: EntitySyncState] = [:]
            for item in items {
                if item.status == .rejected {
                    map[item.entityId] = EntitySyncState(status: .rejected, rejectReason: item.rejectReason)
                } else if map[item.entityId] == nil {
                    map[item.entityId] = EntitySyncState(status: .pending, rejectReason: nil)
                }
            }
            return map
        }
    }

    // MARK: SyncRepository

    public func observeState() -> AsyncStream<SyncState> {
        items.stream().mapStream { items in
            let grouped = Dictionary(grouping: items, by: \.tripId)
            let trips = grouped.map { TripSyncState(tripId: $0.key, items: $0.value.sorted { $0.clientAt < $1.clientAt }) }
                .sorted { lhs, rhs in
                    if lhs.isPaused != rhs.isPaused { return lhs.isPaused }
                    return (lhs.items.first?.clientAt ?? .distantFuture) < (rhs.items.first?.clientAt ?? .distantFuture)
                }
            return SyncState(trips: trips)
        }
    }

    public func discard(_ id: MutationID) async throws {
        // TODO(api): reload the entity with getExpense / getItinerary / getTrip before dropping the mutation.
        await simulatedLatency()
        let tripId = items.update { list -> TripID? in
            let tripId = list.first { $0.id == id }?.tripId
            list.removeAll { $0.id == id }
            return tripId
        }
        if let tripId { scheduleSend(tripId: tripId) }
    }

    public func retry(_ id: MutationID) async throws {
        await simulatedLatency()
        let tripId = items.update { list -> TripID? in
            guard let index = list.firstIndex(where: { $0.id == id }) else { return nil }
            list[index].status = .queued
            list[index].rejectReason = nil
            return list[index].tripId
        }
        if let tripId { scheduleSend(tripId: tripId) }
    }

    // MARK: Fake sender

    private func scheduleSend(tripId: TripID) {
        let delay = sendDelayNanoseconds
        Task { [items] in
            try? await Task.sleep(nanoseconds: delay)
            items.update { list in
                let queue = list.filter { $0.tripId == tripId }.sorted { $0.clientAt < $1.clientAt }
                guard queue.first?.status != .rejected else { return }
                let sent = Set(queue.map(\.id))
                list.removeAll { sent.contains($0.id) }
            }
        }
    }
}

extension PlaceholderOutbox {
    /// Wireframe 08 / 09: Đà Lạt paused by a rejected expense, two items waiting behind it.
    public static var sampleItems: [SyncItem] {
        let dalat = PlaceholderSeed.DaLat.trip
        return [
            SyncItem(id: MutationID("op-1"), tripId: dalat, entity: .expense, entityId: "exp-dalat-night-market",
                     label: "Chợ đêm", operation: .create, status: .rejected,
                     clientAt: Date().addingTimeInterval(-3_600), rejectReason: .tripLocked),
            SyncItem(id: MutationID("op-2"), tripId: dalat, entity: .expense, entityId: "exp-dalat-taxi",
                     label: "Taxi về khách sạn", operation: .create, status: .queued,
                     clientAt: Date().addingTimeInterval(-3_000)),
            SyncItem(id: MutationID("op-3"), tripId: dalat, entity: .place, entityId: "place-dalat-peak",
                     label: "Đỉnh Langbiang", operation: .update, status: .queued,
                     clientAt: Date().addingTimeInterval(-2_400)),
        ]
    }
}
