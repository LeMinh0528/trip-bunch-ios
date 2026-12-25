import CoreModel
import Database
import Foundation
import GRDB
import HistoryDomain
import NetworkClient
import OpenAPIRuntime

/// One cached `history_page` row (LOCAL_DATA_MODEL §12); `data` is the server's JSON object as text.
struct HistoryPageRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "history_page"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var eventId, tripId, category, type: String
    var actorMemberId: String?
    var entityId, data: String
    var occurredAt: Date

    init(_ e: Components.Schemas.HistoryEntry) {
        eventId = e.eventId
        tripId = e.tripId
        category = e.category.rawValue
        type = e._type
        actorMemberId = e.actorMemberId?.value1
        entityId = e.entityId
        data = (try? JSONEncoder().encode(e.data.additionalProperties)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        occurredAt = e.occurredAt
    }

    /// nil = a `type` without a sentence key in the app: the row is skipped (BACKEND_CONTRACTS §12.6.1).
    func domain(_ context: HistoryContext) -> HistoryEntry? {
        guard let object = (try? JSONSerialization.jsonObject(with: Data(data.utf8))) as? [String: Any],
              let sentence = HistoryText.sentence(type, object, context, actor: actorMemberId) else { return nil }
        let category = HistoryCategory(rawValue: category) ?? .trip
        return HistoryEntry(
            id: HistoryEventID(eventId), tripId: TripID(tripId), category: category, type: sentence.type,
            actorMemberId: actorMemberId.map(MemberID.init), actorName: actorMemberId.flatMap { context.names[$0] },
            data: sentence.values, amounts: sentence.amounts, dates: sentence.dates, occurredAt: occurredAt,
            targetId: entityId, isOpenable: [.expense, .itinerary, .wishlist].contains(category) && !type.hasSuffix("deleted")
        )
    }
}

/// What the mapping looks up locally: member names, the trip's base currency, day numbers (Ngày n by date order).
struct HistoryContext: Sendable {
    var names: [String: String] = [:]
    var baseCurrency: CurrencyCode?
    var dayNumbers: [String: Int] = [:]

    static func load(_ tripId: String, _ db: GRDB.Database) throws -> HistoryContext {
        let members = try Row.fetchAll(db, sql: "SELECT id, display_name FROM trip_members WHERE trip_id = ?", arguments: [tripId])
        let days = try String.fetchAll(db, sql: "SELECT id FROM trip_days WHERE trip_id = ? ORDER BY date", arguments: [tripId])
        let base = try String.fetchOne(db, sql: "SELECT base_currency FROM trips WHERE id = ?", arguments: [tripId])
        return HistoryContext(
            names: Dictionary(members.map { ($0["id"] as String, $0["display_name"] as String) }, uniquingKeysWith: { a, _ in a }),
            baseCurrency: base.map { CurrencyCode($0) },
            dayNumbers: Dictionary(days.enumerated().map { ($1, $0 + 1) }, uniquingKeysWith: { a, _ in a })
        )
    }
}

/// Server `type` + `data` (BACKEND_CONTRACTS §12.6.1) → the SCR-020 sentence key (`his_<type>`) and its placeholders.
enum HistoryText {
    struct Sentence: Equatable {
        var type: String
        var values: [String: String] = [:]
        var amounts: [String: Money] = [:]
        var dates: [String: LocalDate] = [:]
    }

    static func sentence(_ type: String, _ data: [String: Any], _ context: HistoryContext, actor: String? = nil) -> Sentence? {
        // Every `*_member_id` → `<x>` = that member's current name (BR-HIS-01); `member_id` → `member`.
        var names: [String: String] = [:]
        for (key, value) in data where key.hasSuffix("member_id") {
            guard let id = value as? String, let name = context.names[id] else { continue }
            let base = String(key.dropLast("member_id".count)).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
            names[base.isEmpty ? "member" : base] = name
        }
        let text = { (key: String) in data[key] as? String ?? "" }
        func money(_ object: [String: Any], currency: CurrencyCode?) -> Money? {
            guard let amount = (object["amount"] as? NSNumber)?.int64Value,
                  let code = (object["currency"] as? String).map { CurrencyCode($0) } ?? currency else { return nil }
            return Money(amount, code)
        }
        func day(_ key: String) -> String { (data[key] as? String).flatMap { context.dayNumbers[$0] }.map(String.init) ?? "" }
        func place(_ type: String, day dayKey: String?) -> Sentence {
            var values = ["place": text("name")]
            if let dayKey { values["n"] = day(dayKey) }
            return Sentence(type: type, values: values)
        }

        switch type {
        case "expense.created":
            return Sentence(type: "expense_created", values: ["title": text("title")],
                            amounts: money(data, currency: nil).map { ["amount": $0] } ?? [:])
        case "expense.updated":
            var amounts: [String: Money] = [:]
            amounts["old"] = (data["before"] as? [String: Any]).flatMap { money($0, currency: nil) }
            amounts["new"] = money(data, currency: nil)
            return Sentence(type: "expense_updated", values: ["title": text("title")], amounts: amounts)
        case "settlement.paid", "settlement.unpaid":
            // Settlement amounts are in the trip's base currency.
            return Sentence(type: type == "settlement.paid" ? "settlement_paid" : "settlement_unpaid",
                            values: ["to": names["to"] ?? ""],
                            amounts: money(data, currency: context.baseCurrency).map { ["amount": $0] } ?? [:])
        case "settlement.plan_created": return Sentence(type: "plan_created")
        case "settlement.all_paid": return Sentence(type: "plan_all_paid")
        case "trip.status_changed":
            switch (data["from"] as? String, data["to"] as? String) {
            case ("planning", "ongoing"): return Sentence(type: "trip_started")
            case (_, "settling"): return Sentence(type: "trip_ended")
            case ("settling", "ongoing"): return Sentence(type: "trip_reopened")
            default: return nil // settling → settled: shown by settlement.all_paid
            }
        case "trip.updated":
            let changed = data["changed"] as? [String: Any] ?? [:]
            guard let field = (changed["start_date"] ?? changed["end_date"]) as? [String: Any] else { return nil }
            var dates: [String: LocalDate] = [:]
            dates["old"] = (field["before"] as? String).flatMap(LocalDate.init(iso:))
            dates["new"] = (field["after"] as? String).flatMap(LocalDate.init(iso:))
            return Sentence(type: "trip_dates_changed", dates: dates)
        case "member.joined", "member.claimed": // the Owner approved a request (new name / a placeholder)
            return Sentence(type: "member_approved", values: ["member": names["member"] ?? ""])
        case "member.placeholder_added": return Sentence(type: "member_placeholder_added", values: ["member": text("name")])
        case "member.removed": return Sentence(type: "member_removed", values: ["member": names["member"] ?? ""])
        case "place.created": return place("place_created", day: "day_id")
        case "place.deleted": return place("place_deleted", day: "day_id")
        case "wishlist.added": return place("wishlist_added", day: nil)
        case "wishlist.scheduled": return place("wishlist_scheduled", day: "to_day_id")
        case "wishlist.unscheduled": return place("wishlist_unscheduled", day: "from_day_id")
        // Chuẩn bị (SCR-036): assigned to oneself = "đã nhận", null = "đã bỏ nhận", someone else = "đã giao … cho …".
        case "prep.created": return Sentence(type: "prep_created", values: ["title": text("title")])
        case "prep.assigned":
            let to = data["assignee_member_id"] as? String
            if to == nil { return Sentence(type: "prep_unassigned", values: ["title": text("title")]) }
            if to == actor { return Sentence(type: "prep_claimed", values: ["title": text("title")]) }
            return Sentence(type: "prep_assigned", values: ["title": text("title"), "member": names["assignee"] ?? ""])
        case "prep.done": return Sentence(type: "prep_done", values: ["title": text("title")])
        case "prep.undone": return Sentence(type: "prep_undone", values: ["title": text("title")])
        case "prep.deleted": return Sentence(type: "prep_deleted", values: ["title": text("title")])
        default: return nil // no sentence in the app yet: skipped, never crashes
        }
    }
}

/// History is an online read (`listHistory`, not in change_log); the first unfiltered page is kept in `history_page`
/// for offline (FR-SYNC-01), replaced on every load.
actor HistoryStore: HistoryRepository {
    private let api: APIClient
    private let database: AppDatabase

    init(api: APIClient, database: AppDatabase) {
        self.api = api
        self.database = database
    }

    func loadPage(_ tripId: TripID, filter: HistoryFilter, cursor: String?) async throws -> HistoryPage {
        let trip = tripId.rawValue
        let page = try await api.call { client in
            try await client.listHistory(
                path: .init(tripId: trip),
                query: .init(
                    category: filter.category.flatMap { Components.Schemas.HistoryCategory(rawValue: $0.rawValue) },
                    member: filter.actorMemberId?.rawValue, cursor: cursor
                )
            ).ok.body.json
        }
        let rows = page.items.map(HistoryPageRow.init)
        let context = try await database.writer.write { db -> HistoryContext in
            if filter == HistoryFilter() && cursor == nil {
                try HistoryPageRow.filter(sql: "trip_id = ?", arguments: [trip]).deleteAll(db)
                for row in rows { try row.save(db) }
            }
            return try HistoryContext.load(trip, db)
        }
        return HistoryPage(entries: rows.compactMap { $0.domain(context) }, nextCursor: page.nextCursor, isStale: false)
    }

    func cachedPage(_ tripId: TripID) async -> HistoryPage? {
        let trip = tripId.rawValue
        guard let (rows, context) = try? await database.writer.read({ db in
            (try HistoryPageRow.filter(sql: "trip_id = ?", arguments: [trip]).order(sql: "occurred_at DESC").fetchAll(db),
             try HistoryContext.load(trip, db))
        }), !rows.isEmpty else { return nil }
        return HistoryPage(entries: rows.compactMap { $0.domain(context) }, nextCursor: nil, isStale: true)
    }
}

package func makeHistoryRepository(api: APIClient, database: AppDatabase) -> any HistoryRepository {
    HistoryStore(api: api, database: database)
}
