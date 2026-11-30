import CoreModel
@testable import Database
import Foundation
import GRDB
@testable import HistoryData
import HistoryDomain
@testable import NetworkClient
@testable import SettlementData
import SettlementDomain
@testable import Sync
import XCTest

/// Settlement apply rules (version, cancel, delete) and the history page mapping + offline cache.
final class SettlementHistoryTests: XCTestCase {
    private var database: AppDatabase!
    private var api: APIClient!

    override func setUp() async throws {
        database = try AppDatabase(path: nil)
        api = APIClient(baseURL: URL(string: "http://localhost:1/v1")!, appVersion: "1.0.0")
        await api.session.save(nil)
    }

    private func change(_ json: String) throws -> Components.Schemas.ChangeItem {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Components.Schemas.ChangeItem.self, from: Data(json.utf8))
    }

    private func settlementJSON(version: Int, status: String) -> String {
        """
        {"seq": \(version), "entity": "settlements", "op": "upsert", "id": "s1", "version": \(version), "data": {
          "id": "s1", "trip_id": "t1", "plan_round": 1, "from_member_id": "m2", "to_member_id": "m1",
          "amount": 450000, "status": "\(status)", "version": \(version)}}
        """
    }

    func testSettlementApplyKeepsNewerAndDeletes() async throws {
        let handler = SettlementSyncHandler()
        let engine = SyncEngine(database: database, api: api, handlers: [handler])
        let store = SettlementStore(api: api, database: database, sync: engine)

        let paid = try change(settlementJSON(version: 2, status: "paid"))
        let stale = try change(settlementJSON(version: 1, status: "pending"))
        try await database.writer.write {
            try handler.apply(paid, tripId: "t1", snapshot: false, db: $0)
            try handler.apply(stale, tripId: "t1", snapshot: false, db: $0) // older version: ignored
        }
        let rows = await firstValue(store.observeSettlements(TripID("t1")))
        XCTAssertEqual(rows?.map(\.status), [.paid])
        XCTAssertEqual(rows?.first?.amount, 450_000)
        XCTAssertEqual(rows?.first?.from, MemberID("m2"))

        let delete = try change(#"{"seq": 3, "entity": "settlements", "op": "delete", "id": "s1", "data": null}"#)
        try await database.writer.write { try handler.apply(delete, tripId: "t1", snapshot: false, db: $0) }
        let count = try await database.writer.read { try SettlementRow.fetchCount($0) }
        XCTAssertEqual(count, 0)
    }

    private func entry(_ id: String, _ category: String, _ type: String, actor: String?, data: String) throws
        -> Components.Schemas.HistoryEntry {
        let actorJSON = actor.map { "\"\($0)\"" } ?? "null"
        let json = """
            {"event_id": "\(id)", "trip_id": "t1", "category": "\(category)", "type": "\(type)",
             "actor_member_id": \(actorJSON), "entity_id": "x\(id)", "occurred_at": "2026-12-12T02:0\(id.suffix(1)):00Z",
             "data": \(data)}
            """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Components.Schemas.HistoryEntry.self, from: Data(json.utf8))
    }

    /// Rows of BACKEND_CONTRACTS §12.6.1 → sentence keys + placeholders; unknown / keyless types are skipped.
    func testHistoryMappingFollowsTheContractAndCachesOffline() async throws {
        let entries = try [
            entry("h1", "settlement", "settlement.paid", actor: "m2", data: #"{"from_member_id": "m2", "to_member_id": "m1", "amount": 450000}"#),
            entry("h2", "expense", "expense.updated", actor: "m1", data: """
                {"title": "Ăn tối", "kind": "expense", "amount": 900000, "currency": "VND", "amount_base": 900000,
                 "before": {"title": "Ăn tối", "kind": "expense", "amount": 800000, "currency": "VND", "amount_base": 800000}}
                """),
            entry("h3", "trip", "trip.updated", actor: "m1",
                  data: #"{"changed": {"start_date": {"before": "2026-10-12", "after": "2026-10-14"}}}"#),
            entry("h4", "wishlist", "wishlist.scheduled", actor: "m2", data: #"{"name": "Đồi chè", "from_day_id": null, "to_day_id": "d2"}"#),
            entry("h5", "member", "member.owner_transferred", actor: "m1", data: #"{"from_member_id": "m1", "to_member_id": "m2"}"#),
        ]
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO trips (id, title, description, icon, color, timezone, base_currency, status, my_member_id, my_role,
                                   created_at, updated_at, version)
                VALUES ('t1', 'Đà Lạt', 'd', 'plane', 'blue', 'Asia/Ho_Chi_Minh', 'VND', 'settling', 'm1', 'owner', '', '', 1);
                INSERT INTO trip_members (id, trip_id, display_name, role, is_placeholder, joined_at, version)
                VALUES ('m1', 't1', 'Minh', 'owner', 0, '', 1), ('m2', 't1', 'Lan', 'participant', 0, '', 1);
                INSERT INTO trip_days (id, trip_id, date, version) VALUES ('d1', 't1', '2026-12-12', 1), ('d2', 't1', '2026-12-13', 1);
                """)
            for e in entries { try HistoryPageRow(e).save(db) }
        }

        let cached = await HistoryStore(api: api, database: database).cachedPage(TripID("t1"))
        let page = try XCTUnwrap(cached)
        XCTAssertTrue(page.isStale)
        let byType = Dictionary(page.entries.map { ($0.type, $0) }, uniquingKeysWith: { a, _ in a })
        XCTAssertEqual(page.entries.count, 4) // member.owner_transferred has no sentence: skipped

        let paid = try XCTUnwrap(byType["settlement_paid"])
        XCTAssertEqual(paid.actorName, "Lan")
        XCTAssertEqual(paid.data["to"], "Minh")
        XCTAssertEqual(paid.amounts["amount"], Money(450_000, "VND")) // trip base currency
        XCTAssertFalse(paid.isOpenable)

        let updated = try XCTUnwrap(byType["expense_updated"])
        XCTAssertEqual(updated.amounts["old"], Money(800_000, "VND"))
        XCTAssertEqual(updated.amounts["new"], Money(900_000, "VND"))

        let dates = try XCTUnwrap(byType["trip_dates_changed"])
        XCTAssertEqual(dates.dates["old"], LocalDate(year: 2026, month: 10, day: 12))
        XCTAssertEqual(dates.dates["new"], LocalDate(year: 2026, month: 10, day: 14))

        let scheduled = try XCTUnwrap(byType["wishlist_scheduled"])
        XCTAssertEqual(scheduled.data["place"], "Đồi chè")
        XCTAssertEqual(scheduled.data["n"], "2") // d2 is the second day by date

        let context = HistoryContext()
        XCTAssertEqual(HistoryText.sentence("trip.status_changed", ["from": "ongoing", "to": "settling"], context)?.type, "trip_ended")
        XCTAssertEqual(HistoryText.sentence("trip.status_changed", ["from": "settling", "to": "ongoing"], context)?.type, "trip_reopened")
        XCTAssertNil(HistoryText.sentence("trip.status_changed", ["from": "settling", "to": "settled"], context))
        XCTAssertNil(HistoryText.sentence("something.new", [:], context))
    }

    private func firstValue<T: Sendable>(_ stream: AsyncStream<T>) async -> T? {
        for await value in stream { return value }
        return nil
    }
}
