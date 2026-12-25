import CoreModel
import Database
import Foundation
import GRDB
import ItineraryDomain
import NetworkClient
import Sync

// MARK: Rows (LOCAL_DATA_MODEL §12; columns = openapi JSON names)

struct DayRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "trip_days"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var id, tripId, date: String
    var note: String?
    var version: Int

    init(_ d: Components.Schemas.TripDay) {
        id = d.id
        tripId = d.tripId
        date = d.date
        note = d.note
        version = d.version
    }
}

struct PlaceRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "places"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var id, tripId: String
    var dayId: String?
    /// Fractional index, byte order (FR-MAP-05).
    var position, name, kind: String
    /// "HH:MM".
    var plannedStartTime: String?
    var plannedDurationMin: Int?
    /// JSON array of `Cost` (the API's `EstimatedCost`).
    var estimatedCosts: String
    var note, url: String?
    var category: String
    var address: String?
    /// `Place.location` flattened; both nil or both set.
    var lat, lng: Double?
    var locationManual: Bool
    var fromWishlist: Bool
    var createdByMemberId: String
    var createdAt, updatedAt: Date
    var deletedAt: Date?
    var version: Int

    init(_ p: Components.Schemas.Place) {
        id = p.id
        tripId = p.tripId
        dayId = p.dayId?.value1
        position = p.position
        name = p.name
        kind = p.kind.rawValue
        plannedStartTime = p.plannedStartTime?.value1
        plannedDurationMin = p.plannedDurationMin
        estimatedCosts = (try? String(decoding: JSONEncoder().encode(p.estimatedCosts), as: UTF8.self)) ?? "[]"
        note = p.note
        url = p.url
        category = p.category.value1.rawValue
        address = p.address
        lat = p.location?.value1.lat
        lng = p.location?.value1.lng
        locationManual = p.location?.value1.manual ?? false
        fromWishlist = p.fromWishlist
        createdByMemberId = p.createdByMemberId
        createdAt = p.createdAt
        updatedAt = p.updatedAt
        deletedAt = p.deletedAt
        version = p.version
    }

    /// A new place written offline; version 0 so any server version replaces it.
    init(id: String, tripId: String, position: String, createdBy: String, draft: PlaceDraft) {
        self.id = id
        self.tripId = tripId
        self.position = position
        createdByMemberId = createdBy
        createdAt = Date()
        updatedAt = createdAt
        version = 0
        fromWishlist = draft.dayId == nil
        name = ""
        kind = PlaceKind.place.rawValue
        estimatedCosts = "[]"
        category = ExpenseCategory.food.rawValue
        locationManual = false
        apply(draft)
    }

    mutating func apply(_ draft: PlaceDraft) {
        dayId = draft.dayId?.rawValue
        kind = draft.kind.rawValue
        name = draft.name
        note = draft.note.isEmpty ? nil : draft.note
        let link = draft.urlText.trimmingCharacters(in: .whitespaces)
        url = link.isEmpty ? nil : link
        category = draft.category.rawValue
        address = draft.address.isEmpty ? nil : draft.address
        location = draft.location
        plannedStartTime = draft.startMinute.map(Clock.text)
        plannedDurationMin = draft.durationMinutes
        estimatedCosts = Cost.json(draft.estimatedCosts.map(Cost.init))
    }

    /// The request-body JSON of every field (create) — the same keys as `PlaceCreate` / `PlaceUpdate`.
    var fields: [String: Any] {
        var out: [String: Any] = [
            "day_id": dayId ?? NSNull(), "position": position, "name": name, "kind": kind,
            "planned_start_time": plannedStartTime ?? NSNull(), "planned_duration_min": plannedDurationMin ?? NSNull(),
            "estimated_costs": (try? JSONSerialization.jsonObject(with: Data(estimatedCosts.utf8))) ?? [],
            "note": note ?? NSNull(), "url": url ?? NSNull(), "category": category, "address": address ?? NSNull(),
            "location": location.map { ["lat": $0.lat, "lng": $0.lng, "manual": $0.manual] as [String: Any] } ?? NSNull(),
        ]
        out["id"] = id
        return out
    }

    var location: GeoPoint? {
        get { lat.flatMap { lat in lng.map { GeoPoint(lat: lat, lng: $0, manual: locationManual) } } }
        set {
            lat = newValue?.lat
            lng = newValue?.lng
            locationManual = newValue?.manual ?? false
        }
    }

    func domain(rank: Int, votes: [MemberID], status: SyncStatus) -> Place {
        Place(
            id: PlaceID(id), tripId: TripID(tripId), dayId: dayId.map { DayID($0) }, position: rank, name: name, note: note,
            url: url.flatMap(URL.init(string:)), category: ExpenseCategory(rawValue: category) ?? .other, address: address,
            location: location, kind: PlaceKind(rawValue: kind) ?? .place, startMinute: plannedStartTime.flatMap(Clock.minutes),
            durationMinutes: plannedDurationMin, estimatedCosts: Cost.parse(estimatedCosts).map(\.domain),
            fromWishlist: fromWishlist, createdBy: MemberID(createdByMemberId), createdAt: createdAt, voterIds: votes,
            syncStatus: status, version: version
        )
    }
}

struct VoteRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "place_votes"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var placeId, memberId: String
    var createdAt: Date
}

/// One `EstimatedCost` as stored in `places.estimated_costs` and sent in request bodies.
struct Cost: Codable, Equatable {
    var label: String?
    var amount: Int64
    var currency: String
    var type: String

    init(_ c: EstimatedCost) {
        label = c.label
        amount = c.amount.amount
        currency = c.amount.currency.rawValue
        type = c.type.rawValue
    }

    var domain: EstimatedCost {
        EstimatedCost(label: label, amount: Money(amount, CurrencyCode(currency)), type: CostType(rawValue: type) ?? .total)
    }

    static func parse(_ json: String) -> [Cost] { (try? JSONDecoder().decode([Cost].self, from: Data(json.utf8))) ?? [] }
    static func json(_ costs: [Cost]) -> String {
        (try? String(decoding: JSONEncoder().encode(costs), as: UTF8.self)) ?? "[]"
    }
}

/// "HH:MM" ↔ minutes after midnight.
enum Clock {
    static func text(_ minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60 % 24, minutes % 60) }
    static func minutes(_ text: String) -> Int? {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : nil
    }
}

/// Fractional index keys (FR-MAP-05): base-62 digits in ASCII order, so the server's byte comparison (COLLATE "C")
/// and SQLite's BINARY order agree. A key never ends in "0", so there is always room between two keys.
enum FractionalIndex {
    private static let digits = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")

    /// A key after `a` and before `b` (nil = open end); requires a < b.
    static func between(_ a: String?, _ b: String?) -> String {
        let lower = (a ?? "").compactMap { digits.firstIndex(of: $0) }
        let upper = b.map { $0.compactMap { digits.firstIndex(of: $0) } }
        return String(midpoint(lower, upper).map { digits[$0] })
    }

    private static func midpoint(_ a: [Int], _ b: [Int]?) -> [Int] {
        if let b {
            // Shared prefix (a padded with zeros) stays; recurse on what follows it.
            var n = 0
            while n < b.count, (n < a.count ? a[n] : 0) == b[n] { n += 1 }
            if n > 0 { return Array(b[..<n]) + midpoint(Array(a.dropFirst(n)), Array(b.dropFirst(n))) }
        }
        let low = a.first ?? 0
        let high = b?.first ?? digits.count
        if high - low > 1 { return [(low + high) / 2] }
        // Adjacent digits: keep a's digit and find room after it.
        if let b, b.count > 1 { return [b[0]] }
        return [low] + midpoint(Array(a.dropFirst()), nil)
    }
}

// MARK: Writing server data (LOCAL_DATA_MODEL §2)

enum ItineraryLocal {
    static func saveDay(_ d: Components.Schemas.TripDay, force: Bool, db: GRDB.Database) throws {
        if !force, let old = try DayRow.fetchOne(db, key: d.id), d.version <= old.version { return }
        try DayRow(d).save(db)
    }

    static func savePlace(_ p: Components.Schemas.Place, force: Bool, db: GRDB.Database) throws {
        guard p.deletedAt == nil else { return try removePlace(p.id, db: db) }
        if !force, let old = try PlaceRow.fetchOne(db, key: p.id), p.version <= old.version { return }
        try PlaceRow(p).save(db)
    }

    static func removePlace(_ id: String, db: GRDB.Database) throws {
        try PlaceRow.deleteOne(db, key: id)
        try db.execute(sql: "DELETE FROM place_locate_pending WHERE place_id = ?", arguments: [id])
        try VoteRow.filter(sql: "place_id = ?", arguments: [id]).deleteAll(db)
    }

    /// `place_votes` has no version: replace every vote of the place. My own vote stays as I set it while my
    /// `place_vote` mutation waits, or a pull before the outbox sends would undo my tap (same rule as the favourite).
    static func replaceVotes(_ placeId: String, _ votes: [(member: String, at: Date)], db: GRDB.Database) throws {
        let pending = try PendingMutation.exists(db, entity: .placeVote, entityId: voteEntityId(placeId))
        let me = pending ? try myMemberId(placeId: placeId, db: db) : nil
        let mine = try me.flatMap { try VoteRow.fetchOne(db, key: ["place_id": placeId, "member_id": $0]) }
        try VoteRow.filter(sql: "place_id = ?", arguments: [placeId]).deleteAll(db)
        for vote in votes where vote.member != me {
            try VoteRow(placeId: placeId, memberId: vote.member, createdAt: vote.at).insert(db)
        }
        try mine?.insert(db)
    }

    static func clear(_ tripId: String, db: GRDB.Database) throws {
        try db.execute(sql: "DELETE FROM place_votes WHERE place_id IN (SELECT id FROM places WHERE trip_id = ?)", arguments: [tripId])
        try PlaceRow.filter(sql: "trip_id = ?", arguments: [tripId]).deleteAll(db)
        try DayRow.filter(sql: "trip_id = ?", arguments: [tripId]).deleteAll(db)
    }

    /// `pending_mutations.entity_id` of a vote: kept apart from the place's own id so the place badge and the vote
    /// queue entry do not mix.
    static func voteEntityId(_ placeId: String) -> String { "\(placeId)#vote" }

    static func myMemberId(placeId: String, db: GRDB.Database) throws -> String? {
        try String.fetchOne(db, sql: """
            SELECT t.my_member_id FROM trips t JOIN places p ON p.trip_id = t.id WHERE p.id = ?
            """, arguments: [placeId])
    }
}

// MARK: Sync handler (trip_days, places, place_votes; outbox entities place, place_vote)

struct ItinerarySyncHandler: SyncHandler {
    let changeEntities: Set<Components.Schemas.ChangeEntity> = [.tripDays, .places, .placeVotes]
    let mutationEntities: Set<SyncEntity> = [.place, .placeVote]

    func apply(_ change: Components.Schemas.ChangeItem, tripId: String, snapshot: Bool, db: GRDB.Database) throws {
        switch (change.entity, change.op, change.data) {
        case (.tripDays, .delete, _): try DayRow.deleteOne(db, key: change.id)
        case (.tripDays, .upsert, .TripDay(let day)?): try ItineraryLocal.saveDay(day, force: snapshot, db: db)
        case (.places, .delete, _): try ItineraryLocal.removePlace(change.id, db: db)
        case (.places, .upsert, .Place(let place)?): try ItineraryLocal.savePlace(place, force: snapshot, db: db)
        case (.placeVotes, .delete, _): try ItineraryLocal.replaceVotes(change.id, [], db: db)
        case (.placeVotes, _, .PlaceVotes(let votes)?):
            try ItineraryLocal.replaceVotes(votes.placeId, votes.votes.map { ($0.memberId, $0.createdAt) }, db: db)
        default: break // another shape: ignored, the next snapshot repairs it
        }
    }

    func clear(tripId: String, db: GRDB.Database) throws { try ItineraryLocal.clear(tripId, db: db) }

    func send(_ mutation: PendingMutation, api: APIClient) async throws -> @Sendable (GRDB.Database) throws -> Void {
        let clientAt = mutation.clientAt
        if mutation.kind == .placeVote {
            let placeId = mutation.payloadObject["place_id"] as? String ?? ""
            let on = mutation.payloadObject["on"] as? Bool ?? true
            _ = try await api.call { client in
                if on {
                    _ = try await client.votePlace(path: .init(placeId: placeId), headers: .init(xClientAt: clientAt)).noContent
                } else {
                    _ = try await client.unvotePlace(path: .init(placeId: placeId), headers: .init(xClientAt: clientAt)).noContent
                }
            }
            return { _ in } // the optimistic vote is already right; the server's place_votes arrive with the next pull
        }

        let id = mutation.entityId
        switch mutation.operation {
        case .create:
            let body = try JSONDecoder().decode(Components.Schemas.PlaceCreate.self, from: Data(mutation.payload.utf8))
            let tripId = mutation.tripId
            let place = try await api.call { client -> Components.Schemas.Place in
                let output = try await client.createPlace(path: .init(tripId: tripId), headers: .init(xClientAt: clientAt), body: .json(body))
                if case .created(let created) = output { return try created.body.json }
                return try output.ok.body.json // same id sent again (FR-SYNC-20)
            }
            return { try ItineraryLocal.savePlace(place, force: true, db: $0) }
        case .update:
            var fields = mutation.payloadObject
            fields["version"] = mutation.baseVersion ?? 0
            let cleared = Set(fields.filter { $0.value is NSNull }.map(\.key))
            let body = try JSONDecoder().decode(
                Components.Schemas.PlaceUpdate.self, from: JSONSerialization.data(withJSONObject: fields)
            )
            let place = try await ExplicitNulls.$keys.withValue(cleared) {
                try await api.call { client in
                    try await client.updatePlace(path: .init(placeId: id), headers: .init(xClientAt: clientAt), body: .json(body)).ok.body.json
                }
            }
            return { try ItineraryLocal.savePlace(place, force: true, db: $0) }
        case .delete:
            let version = mutation.baseVersion ?? 0
            _ = try await api.call { client in
                try await client.deletePlace(path: .init(placeId: id), query: .init(version: version), headers: .init(xClientAt: clientAt)).noContent
            }
            return { try ItineraryLocal.removePlace(id, db: $0) }
        }
    }

    /// Dropped (discarded at SCR-025, or 409): the server's latest place and votes from `GET /itinerary`.
    func reload(_ mutation: PendingMutation, api: APIClient, database: AppDatabase) async {
        let tripId = mutation.tripId
        let placeId = mutation.kind == .placeVote ? (mutation.payloadObject["place_id"] as? String ?? "") : mutation.entityId
        guard let itinerary = try? await api.call({ try await $0.getItinerary(path: .init(tripId: tripId)).ok.body.json }) else { return }
        try? await database.writer.write { db in
            if let place = itinerary.places.first(where: { $0.id == placeId }) {
                try ItineraryLocal.savePlace(place, force: true, db: db)
            } else {
                try ItineraryLocal.removePlace(placeId, db: db) // deleted on the server
            }
            let votes = itinerary.votes.first { $0.placeId == placeId }?.votes.map { ($0.memberId, $0.createdAt) } ?? []
            try ItineraryLocal.replaceVotes(placeId, votes, db: db)
        }
    }
}

package func makeItinerarySyncHandler() -> any SyncHandler { ItinerarySyncHandler() }
