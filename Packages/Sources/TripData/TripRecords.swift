import CoreModel
import Database
import Foundation
import GRDB
import NetworkClient
import Sync
import TripDomain

// MARK: Rows (LOCAL_DATA_MODEL §12; columns = openapi JSON names, `Trip.me.*` flattened)

struct TripRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "trips"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    struct Preview: Codable, Equatable, Sendable {
        var memberId: String
        var displayName: String
        var isPlaceholder: Bool
        enum CodingKeys: String, CodingKey {
            case memberId = "member_id", displayName = "display_name", isPlaceholder = "is_placeholder"
        }
    }

    var id, title, description, icon, color: String
    var startDate, endDate, destinationName: String?
    var timezone, baseCurrency, status: String
    var memberCount: Int
    var memberPreview: [Preview]
    var myMemberId, myRole: String
    var isFavorite: Bool
    var favoritedAt: Date?
    /// Not in the payload: the cached join link (FR-MEM-19), kept across upserts.
    var joinUrl: String?
    var createdAt, updatedAt: Date
    var archivedAt, deletedAt: Date?
    var version: Int
    var chatEnabled: Bool

    init(_ t: Components.Schemas.Trip, joinUrl: String?) {
        id = t.id
        title = t.title
        description = t.description
        icon = t.icon.rawValue
        color = t.color.rawValue
        startDate = t.startDate?.value1
        endDate = t.endDate?.value1
        destinationName = t.destinationName
        timezone = t.timezone
        baseCurrency = t.baseCurrency
        status = t.status.rawValue
        memberCount = t.memberCount ?? 1
        memberPreview = (t.memberPreview ?? []).map {
            Preview(memberId: $0.memberId, displayName: $0.displayName, isPlaceholder: $0.isPlaceholder)
        }
        myMemberId = t.me.memberId
        myRole = t.me.role.rawValue
        isFavorite = t.me.isFavorite
        favoritedAt = t.me.favoritedAt
        self.joinUrl = joinUrl
        createdAt = t.createdAt
        updatedAt = t.updatedAt
        archivedAt = t.archivedAt
        deletedAt = t.deletedAt
        version = t.version
        chatEnabled = t.chatEnabled
    }

    var domain: Trip { domain(hasExpenses: false) }

    /// `hasExpenses` comes from the local `expenses` table (FR-TRIP-03 locks the base currency); the API `Trip` has no
    /// such flag.
    func domain(hasExpenses: Bool) -> Trip {
        Trip(
            id: TripID(id), title: title, description: description,
            icon: TripIconKey(rawValue: icon) ?? .plane, color: TripColorKey(rawValue: color) ?? .blue,
            startDate: startDate.flatMap(localDate), endDate: endDate.flatMap(localDate), destinationName: destinationName,
            timezone: timezone, baseCurrency: CurrencyCode(baseCurrency), status: TripStatus(rawValue: status) ?? .planning,
            archivedAt: archivedAt, myMemberId: MemberID(myMemberId), myRole: MemberRole(rawValue: myRole) ?? .participant,
            isFavorite: isFavorite, favoritedAt: favoritedAt, joinURL: joinUrl.flatMap(URL.init(string:)),
            hasExpenses: hasExpenses, version: version, memberCount: memberCount,
            memberPreview: memberPreview.map { MemberPreview(id: MemberID($0.memberId), displayName: $0.displayName, isPlaceholder: $0.isPlaceholder) },
            chatEnabled: chatEnabled
        )
    }

    /// Ids of trips with at least one live local expense.
    static func withExpenses(_ db: GRDB.Database) throws -> Set<String> {
        Set(try String.fetchAll(db, sql: "SELECT DISTINCT trip_id FROM expenses WHERE deleted_at IS NULL"))
    }
}

struct MemberRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "trip_members"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var id, tripId: String
    var userId: String?
    var displayName: String
    var nickname: String?
    var role: String
    var isPlaceholder: Bool
    var claimedAt: Date?
    var joinedAt: Date
    var leftAt: Date?
    var mergedIntoMemberId: String?
    var version: Int

    init(_ m: Components.Schemas.Member) {
        id = m.id
        tripId = m.tripId
        userId = m.userId?.value1
        displayName = m.displayName
        nickname = m.nickname
        role = m.role.rawValue
        isPlaceholder = m.isPlaceholder
        claimedAt = m.claimedAt
        joinedAt = m.joinedAt
        leftAt = m.leftAt
        mergedIntoMemberId = m.mergedIntoMemberId?.value1
        version = m.version
    }

    func domain(me: String?) -> TripMember {
        TripMember(
            id: MemberID(id), tripId: TripID(tripId), userId: userId.map { UserID($0) }, displayName: displayName,
            role: MemberRole(rawValue: role) ?? .participant, claimedAt: claimedAt,
            // A placeholder merged into a real member is gone from the group like a member who left (FR-MEM-05).
            leftAt: leftAt ?? (mergedIntoMemberId == nil ? nil : joinedAt), isMe: id == me
        )
    }
}

struct FxRateRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "trip_fx_rates"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var tripId, currency, rateToBase, updatedByMemberId: String
    var updatedAt: Date

    var domain: FxRate? {
        DecimalNumber(string: rateToBase).map { FxRate(currency: CurrencyCode(currency), rateToBase: $0) }
    }
}

/// "YYYY-MM-DD".
func localDate(_ text: String) -> LocalDate? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return LocalDate(year: parts[0], month: parts[1], day: parts[2])
}

// MARK: Writing server data (LOCAL_DATA_MODEL §2)

enum TripLocal {
    /// A `Trip` payload from the server. `force` = 2xx of my own write or a full snapshot: overwrite even when the
    /// version is not newer. Otherwise an older or equal version only refreshes the viewer columns (`me.*`,
    /// `member_count`, `member_preview`). `is_favorite` / `favorited_at` never change while a `trip_favorite`
    /// mutation waits, or a pull would undo the user's tap.
    static func save(_ t: Components.Schemas.Trip, force: Bool, db: GRDB.Database) throws {
        guard t.deletedAt == nil else { return try remove(t.id, db: db) }
        let old = try TripRow.fetchOne(db, key: t.id)
        var row = TripRow(t, joinUrl: old?.joinUrl)
        if let old, !force, t.version <= old.version {
            var kept = old
            kept.myMemberId = row.myMemberId
            kept.myRole = row.myRole
            kept.isFavorite = row.isFavorite
            kept.favoritedAt = row.favoritedAt
            kept.memberCount = row.memberCount
            kept.memberPreview = row.memberPreview
            row = kept
        }
        if let old, try PendingMutation.exists(db, entity: .tripFavorite, entityId: t.id) {
            row.isFavorite = old.isFavorite
            row.favoritedAt = old.favoritedAt
        }
        try row.save(db)
    }

    static func saveMember(_ m: Components.Schemas.Member, force: Bool, db: GRDB.Database) throws {
        if !force, let old = try MemberRow.fetchOne(db, key: m.id), m.version <= old.version { return }
        try MemberRow(m).save(db)
    }

    /// `trip_fx_rates` has no version: always replace the whole table of the trip.
    static func replaceRates(_ tripId: String, _ items: [Components.Schemas.TripFxRate], db: GRDB.Database) throws {
        try FxRateRow.filter(sql: "trip_id = ?", arguments: [tripId]).deleteAll(db)
        for item in items {
            try FxRateRow(tripId: tripId, currency: item.currency, rateToBase: item.rateToBase.value1,
                          updatedByMemberId: item.updatedByMemberId, updatedAt: item.updatedAt).insert(db)
        }
    }

    /// Members and rates of the trip (a full snapshot rewrites them).
    static func clearChildren(_ tripId: String, db: GRDB.Database) throws {
        try MemberRow.filter(sql: "trip_id = ?", arguments: [tripId]).deleteAll(db)
        try FxRateRow.filter(sql: "trip_id = ?", arguments: [tripId]).deleteAll(db)
    }

    /// Deleted, left or removed: every local row of the trip goes; its outbox stays (FR-SYNC-08).
    static func remove(_ tripId: String, db: GRDB.Database) throws {
        try clearChildren(tripId, db: db)
        try TripRow.deleteOne(db, key: tripId)
        try db.execute(sql: "DELETE FROM sync_state WHERE trip_id = ?", arguments: [tripId])
    }
}

// MARK: Sync handler (trips, members, fx rates; outbox entity trip_favorite)

struct TripSyncHandler: SyncHandler {
    let changeEntities: Set<Components.Schemas.ChangeEntity> = [.trips, .tripMembers, .tripFxRates]
    let mutationEntities: Set<SyncEntity> = [.tripFavorite]

    func apply(_ change: Components.Schemas.ChangeItem, tripId: String, snapshot: Bool, db: GRDB.Database) throws {
        switch (change.entity, change.op, change.data) {
        case (.trips, .delete, _): try TripLocal.remove(change.id, db: db)
        case (.trips, .upsert, .Trip(let trip)?): try TripLocal.save(trip, force: snapshot, db: db)
        case (.tripMembers, .delete, _): try MemberRow.deleteOne(db, key: change.id)
        case (.tripMembers, .upsert, .Member(let member)?): try TripLocal.saveMember(member, force: snapshot, db: db)
        case (.tripFxRates, _, .TripFxRates(let rates)?): try TripLocal.replaceRates(change.id, rates.items, db: db)
        case (.tripFxRates, .delete, _): try TripLocal.replaceRates(change.id, [], db: db)
        default: break // payload of another shape: ignored (the next snapshot repairs it)
        }
    }

    func clear(tripId: String, db: GRDB.Database) throws {
        try TripLocal.clearChildren(tripId, db: db)
    }

    /// `PUT` / `DELETE /trips/{id}/favorite` (204, no body: the optimistic row is already right).
    func send(_ mutation: PendingMutation, api: APIClient) async throws -> @Sendable (GRDB.Database) throws -> Void {
        let favorite = mutation.payloadObject["is_favorite"] as? Bool ?? true
        let path = mutation.tripId
        let clientAt = mutation.clientAt
        _ = try await api.call { client in
            if favorite {
                _ = try await client.favoriteTrip(path: .init(tripId: path), headers: .init(xClientAt: clientAt)).noContent
            } else {
                _ = try await client.unfavoriteTrip(path: .init(tripId: path), headers: .init(xClientAt: clientAt)).noContent
            }
        }
        return { _ in }
    }

    func reload(_ mutation: PendingMutation, api: APIClient, database: AppDatabase) async {
        let id = mutation.tripId
        do {
            let trip = try await api.call { try await $0.getTrip(path: .init(tripId: id)).ok.body.json }
            try await database.writer.write { try TripLocal.save(trip, force: true, db: $0) }
        } catch let error as AppError where error.code == .notFound || error.code == .forbidden {
            try? await database.writer.write { try TripLocal.remove(id, db: $0) }
        } catch {}
    }
}
