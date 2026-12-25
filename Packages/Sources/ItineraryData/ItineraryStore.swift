import CoreModel
import Database
import Foundation
import GRDB
import ItineraryDomain
import NetworkClient
import Sync
import TripDomain

/// Days, places and "Muốn đi" votes: GRDB is the source of truth (offline too), filled by delta pull
/// (`ItinerarySyncHandler`). Place create / edit / move / delete and votes are written offline: local row + outbox row
/// in one transaction (CODING_RULES §8.1), sent by `SyncEngine`. Days come from the server (trip dates, `addTripDay`).
actor ItineraryStore: ItineraryRepository, TripDaysRepository {
    private let api: APIClient
    private let database: AppDatabase
    private let sync: SyncEngine

    init(api: APIClient, database: AppDatabase, sync: SyncEngine) {
        self.api = api
        self.database = database
        self.sync = sync
    }

    // MARK: Reading

    nonisolated func observeDays(_ tripId: TripID) -> AsyncStream<[TripDay]> {
        database.observe { db in
            try DayRow.filter(sql: "trip_id = ?", arguments: [tripId.rawValue]).order(sql: "date").fetchAll(db)
                .enumerated().compactMap { index, row in
                    localDate(row.date).map { TripDay(id: DayID(row.id), tripId: tripId, date: $0, index: index + 1, note: row.note) }
                }
        }.removeDuplicates()
    }

    nonisolated func observePlaces(_ tripId: TripID) -> AsyncStream<[Place]> {
        let rows = database.observe { db -> ([PlaceRow], [String: [MemberID]]) in
            let places = try PlaceRow.filter(sql: "trip_id = ? AND deleted_at IS NULL", arguments: [tripId.rawValue])
                .order(sql: "position, id").fetchAll(db)
            let votes = try VoteRow.fetchAll(db, sql: """
                SELECT v.* FROM place_votes v JOIN places p ON p.id = v.place_id WHERE p.trip_id = ? ORDER BY v.created_at DESC
                """, arguments: [tripId.rawValue])
            return (places, Dictionary(grouping: votes, by: \.placeId).mapValues { $0.map { MemberID($0.memberId) } })
        }
        return combineLatest(rows, sync.observeEntityStatuses()).mapStream { data, statuses in
            let (places, votes) = data
            // `position` (fractional key) becomes the rank inside the trip; the domain only compares ranks.
            return places.enumerated().map { rank, row in
                row.domain(rank: rank, votes: votes[row.id] ?? [], status: statuses[row.id]?.status ?? .synced)
            }
        }.removeDuplicates()
    }

    // MARK: Offline writes (place, place_vote)

    func savePlace(_ tripId: TripID, id: PlaceID?, draft: PlaceDraft, createdBy: MemberID) async throws -> Place {
        let saved = try await database.writer.write { db -> PlaceRow in
            if let id {
                guard var row = try PlaceRow.fetchOne(db, key: id.rawValue) else { throw AppError(.notFound) }
                let before = row.fields
                if row.dayId != draft.dayId?.rawValue {
                    row.position = try Self.endPosition(db, tripId: tripId.rawValue, dayId: draft.dayId?.rawValue)
                }
                row.apply(draft)
                try Self.write(row, before: before, db: db)
                try Self.markLocateLater(row, draft, db: db)
                return row
            }
            let position = try Self.endPosition(db, tripId: tripId.rawValue, dayId: draft.dayId?.rawValue)
            let row = PlaceRow(id: PlaceID.make().rawValue, tripId: tripId.rawValue, position: position,
                               createdBy: createdBy.rawValue, draft: draft)
            try row.insert(db)
            let payload = row.fields.filter { !($0.value is NSNull) } // create: an omitted field takes its default
            try PendingMutation.enqueue(db, tripId: row.tripId, entity: .place, entityId: row.id, op: .create,
                                        payload: payload, label: row.name)
            try Self.markLocateLater(row, draft, db: db)
            return row
        }
        sync.kick(tripId.rawValue)
        return saved.domain(rank: 0, votes: [], status: .pending)
    }

    func deletePlace(_ id: PlaceID) async throws {
        let tripId = try await database.writer.write { db -> String? in
            guard var row = try PlaceRow.fetchOne(db, key: id.rawValue) else { return nil }
            let queued = PendingMutation.filter(sql: "entity = 'place' AND entity_id = ? AND status = 'queued'", arguments: [row.id])
            if try queued.filter(sql: "op = 'create'").fetchCount(db) > 0 {
                // Never reached the server: forget the place and its queued writes.
                try queued.deleteAll(db)
                try ItineraryLocal.removePlace(row.id, db: db)
                return nil
            }
            try queued.deleteAll(db) // a delete supersedes queued edits
            row.deletedAt = Date()
            try row.update(db)
            try PendingMutation.enqueue(db, tripId: row.tripId, entity: .place, entityId: row.id, op: .delete,
                                        baseVersion: row.version, label: row.name)
            return row.tripId
        }
        if let tripId { sync.kick(tripId) }
    }

    func movePlace(_ id: PlaceID, to dayId: DayID?, startMinute: Int?) async throws {
        let tripId = try await database.writer.write { db -> String in
            guard var row = try PlaceRow.fetchOne(db, key: id.rawValue) else { throw AppError(.notFound) }
            let before = row.fields
            if row.dayId != dayId?.rawValue {
                row.position = try Self.endPosition(db, tripId: row.tripId, dayId: dayId?.rawValue)
                row.dayId = dayId?.rawValue
            }
            row.plannedStartTime = startMinute.map(Clock.text)
            try Self.write(row, before: before, db: db)
            return row.tripId
        }
        sync.kick(tripId)
    }

    func schedule(_ ids: [PlaceID], to dayId: DayID) async throws {
        let tripIds = try await database.writer.write { db -> Set<String> in
            var trips: Set<String> = []
            for id in ids {
                guard var row = try PlaceRow.fetchOne(db, key: id.rawValue), row.dayId != dayId.rawValue else { continue }
                let before = row.fields
                // Timed items keep their start time; the rest land in "Chưa xếp giờ" (FR-MAP-10).
                row.position = try Self.endPosition(db, tripId: row.tripId, dayId: dayId.rawValue)
                row.dayId = dayId.rawValue
                try Self.write(row, before: before, db: db)
                trips.insert(row.tripId)
            }
            return trips
        }
        tripIds.forEach(sync.kick)
    }

    func setLocation(_ id: PlaceID, _ location: GeoPoint?) async throws {
        let tripId = try await database.writer.write { db -> String in
            guard var row = try PlaceRow.fetchOne(db, key: id.rawValue) else { throw AppError(.notFound) }
            let before = row.fields
            row.location = location
            try Self.write(row, before: before, db: db)
            return row.tripId
        }
        sync.kick(tripId)
    }

    func setVote(_ id: PlaceID, member: MemberID, isOn: Bool) async throws {
        let tripId = try await database.writer.write { db -> String in
            guard let row = try PlaceRow.fetchOne(db, key: id.rawValue) else { throw AppError(.notFound) }
            try VoteRow.deleteOne(db, key: ["place_id": row.id, "member_id": member.rawValue])
            if isOn { try VoteRow(placeId: row.id, memberId: member.rawValue, createdAt: Date()).insert(db) }
            // Only the last tap matters: replace a vote still waiting.
            let entityId = ItineraryLocal.voteEntityId(row.id)
            try PendingMutation.filter(sql: "entity = 'place_vote' AND entity_id = ? AND status = 'queued'", arguments: [entityId])
                .deleteAll(db)
            try PendingMutation.enqueue(db, tripId: row.tripId, entity: .placeVote, entityId: entityId, op: .update,
                                        payload: ["place_id": row.id, "on": isOn], label: row.name)
            return row.tripId
        }
        sync.kick(tripId)
    }

    func locatePending() async {
        let pending = (try? await database.writer.read { db in
            try Row.fetchAll(db, sql: "SELECT place_id, address FROM place_locate_pending").map { ($0["place_id"] as String, $0["address"] as String) }
        }) ?? []
        for (id, address) in pending {
            let row = try? await database.writer.read { try PlaceRow.fetchOne($0, key: id) }
            // Still unlocated with the same address (nobody pinned or edited it meanwhile): look it up once.
            guard let row, row.deletedAt == nil, row.location == nil, row.address == address else {
                try? await clearLocateLater(id)
                continue
            }
            switch await Geocoding.locate(address) {
            case .offline: return // keep them all for the next time the network is back
            case .notFound: try? await clearLocateLater(id)
            case .found(let point):
                try? await setLocation(PlaceID(id), point)
                try? await clearLocateLater(id)
            }
        }
    }

    private func clearLocateLater(_ id: String) async throws {
        try await database.writer.write { try $0.execute(sql: "DELETE FROM place_locate_pending WHERE place_id = ?", arguments: [id]) }
    }

    /// Remembers an address the form could not look up offline; any later save without that state forgets it.
    private static func markLocateLater(_ row: PlaceRow, _ draft: PlaceDraft, db: GRDB.Database) throws {
        if draft.locateLater, row.location == nil, let address = row.address {
            try db.execute(sql: "INSERT OR REPLACE INTO place_locate_pending (place_id, address) VALUES (?, ?)",
                           arguments: [row.id, address])
        } else {
            try db.execute(sql: "DELETE FROM place_locate_pending WHERE place_id = ?", arguments: [row.id])
        }
    }

    // MARK: Online-only

    func addDay(_ tripId: TripID) async throws {
        let day = try await api.call { try await $0.addTripDay(path: .init(tripId: tripId.rawValue)).created.body.json }
        try await database.writer.write { try ItineraryLocal.saveDay(day, force: true, db: $0) }
    }

    // MARK: TripDaysRepository

    func placeCountsByDay(_ tripId: TripID) async -> [Int] {
        (try? await database.writer.read { db in
            try Int.fetchAll(db, sql: """
                SELECT (SELECT count(*) FROM places p WHERE p.day_id = d.id AND p.kind = 'place' AND p.deleted_at IS NULL)
                FROM trip_days d WHERE d.trip_id = ? ORDER BY d.date
                """, arguments: [tripId.rawValue])
        }) ?? []
    }

    /// The server re-dates the days itself when the trip is created or its dates change (FR-MAP-01): pull them, and
    /// report the places that pull sent back to the Wishlist (`moved_to_wishlist`).
    func applyDates(_ tripId: TripID, start _: LocalDate?, end _: LocalDate?) async throws -> [String] {
        let scheduled = (try? await database.writer.read { db in
            try PlaceRow.filter(sql: "trip_id = ? AND day_id IS NOT NULL AND kind = 'place' AND deleted_at IS NULL",
                                arguments: [tripId.rawValue]).fetchAll(db)
        }) ?? []
        await sync.pull(tripId.rawValue)
        let ids = scheduled.map(\.id)
        let wishlist = Set((try? await database.writer.read { db in
            try String.fetchAll(db, sql: "SELECT id FROM places WHERE day_id IS NULL AND id IN (\(ids.map { _ in "?" }.joined(separator: ",")))",
                                arguments: StatementArguments(ids))
        }) ?? [])
        return scheduled.filter { wishlist.contains($0.id) }.map(\.name)
    }

    // MARK: Helpers

    /// A key after the last place of the day (or Wishlist when nil).
    private static func endPosition(_ db: GRDB.Database, tripId: String, dayId: String?) throws -> String {
        let last = try String.fetchOne(db, sql: """
            SELECT max(position) FROM places WHERE trip_id = ? AND day_id IS ? AND deleted_at IS NULL
            """, arguments: [tripId, dayId])
        return FractionalIndex.between(last, nil)
    }

    /// Saves the edited row and queues its changed fields (BR-MAP-02: only what changed, with the base version).
    /// A still-queued create or update of the same place absorbs the change instead of adding a row: a second PATCH
    /// with the old base version would hit 409 on the field the first one changed.
    private static func write(_ row: PlaceRow, before: [String: Any], db: GRDB.Database) throws {
        let after = row.fields
        let changed = after.filter { key, value in key != "id" && !same(value, before[key]) }
        guard !changed.isEmpty else { return }
        try row.update(db)
        if var queued = try PendingMutation
            .filter(sql: "entity = 'place' AND entity_id = ? AND status = 'queued' AND op IN ('create', 'update')", arguments: [row.id])
            .order(sql: "created_at DESC, rowid DESC").fetchOne(db) {
            var payload = queued.payloadObject
            for (key, value) in changed {
                if queued.op == SyncOperation.create.rawValue, value is NSNull { payload.removeValue(forKey: key) } else { payload[key] = value }
            }
            queued.payload = String(decoding: try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]), as: UTF8.self)
            queued.label = row.name
            try queued.update(db)
            return
        }
        try PendingMutation.enqueue(db, tripId: row.tripId, entity: .place, entityId: row.id, op: .update,
                                    payload: changed, baseVersion: row.version, label: row.name)
    }

    private static func same(_ a: Any?, _ b: Any?) -> Bool {
        switch (a, b) {
        case (nil, nil): true
        case let (a as NSObject, b as NSObject): a.isEqual(b)
        default: false
        }
    }
}

/// "YYYY-MM-DD".
func localDate(_ text: String) -> LocalDate? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return LocalDate(year: parts[0], month: parts[1], day: parts[2])
}

package func makeItineraryRepository(api: APIClient, database: AppDatabase, sync: SyncEngine)
    -> any ItineraryRepository & TripDaysRepository {
    ItineraryStore(api: api, database: database, sync: sync)
}
