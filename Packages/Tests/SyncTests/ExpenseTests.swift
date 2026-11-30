import CoreModel
@testable import Database
@testable import ExpenseData
import ExpenseDomain
import Foundation
import GRDB
@testable import NetworkClient
@testable import Sync
@testable import TripData
import XCTest

/// Expense local rules: real outbox bodies, absorbed edits, changed-fields updates, server apply, hasExpenses.
final class ExpenseTests: XCTestCase {
    private var database: AppDatabase!
    private var store: ExpenseStore!

    override func setUp() async throws {
        database = try AppDatabase(path: nil)
        // No session → the engine never sends; the outbox rows stay for the assertions.
        let api = APIClient(baseURL: URL(string: "http://localhost:1/v1")!, appVersion: "1.0.0")
        await api.session.save(nil)
        let engine = SyncEngine(database: database, api: api, handlers: [ExpenseSyncHandler()])
        store = ExpenseStore(api: api, database: database, sync: engine)
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO trips (id, title, description, icon, color, timezone, base_currency, status, my_member_id, my_role,
                                   created_at, updated_at, version)
                VALUES ('t1', 'Đà Lạt', 'd', 'plane', 'blue', 'Asia/Ho_Chi_Minh', 'VND', 'planning', 'm1', 'owner', '', '', 1)
                """)
        }
    }

    private static func dinner(id: String = "e1", title: String = "Ăn tối", note: String? = nil, version: Int = 1) -> Expense {
        Expense(
            id: ExpenseID(id), tripId: TripID("t1"), kind: .expense, title: title, amount: Money(900_000, .vnd),
            fxRate: DecimalNumber(1), fxSource: .sameCurrency, amountBase: 900_000, category: .food,
            spentAt: Date(timeIntervalSince1970: 1_790_000_000), splitMethod: .percent,
            payers: [ExpenseShare(memberId: MemberID("m1"), amount: 900_000, amountBase: 900_000)],
            splits: [
                ExpenseShare(memberId: MemberID("m1"), inputValue: DecimalNumber(string: "50"), amount: 450_000, amountBase: 450_000),
                ExpenseShare(memberId: MemberID("m2"), inputValue: DecimalNumber(string: "50"), amount: 450_000, amountBase: 450_000),
            ],
            note: note, createdBy: MemberID("m1"), version: version
        )
    }

    func testOfflineCreateQueuesARealBodyAndAbsorbsTheNextEdit() async throws {
        try await store.save(Self.dinner(), isNew: true)
        try await store.save(Self.dinner(title: "Ăn tối hải sản", note: "Quán ven hồ"), isNew: false)

        let rows = try await database.writer.read { try PendingMutation.fetchAll($0) }
        XCTAssertEqual(rows.count, 1) // the edit went into the queued create
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.op, "create")
        let body = try ExpenseBody.decode(Components.Schemas.ExpenseCreate.self, row.payloadObject)
        XCTAssertEqual(body.title, "Ăn tối hải sản")
        XCTAssertEqual(body.note, "Quán ven hồ")
        XCTAssertEqual(body.amount.value1, 900_000)
        XCTAssertEqual(body.splitMethod, .percent)
        XCTAssertEqual(body.splits.map { $0.inputValue?.value1 }, ["50", "50"])
        XCTAssertNil(body.fxRate) // same currency as the trip: no rate sent
        XCTAssertEqual(body.spentAt, Date(timeIntervalSince1970: 1_790_000_000))
    }

    func testEditOfASyncedExpenseSendsOnlyChangedFieldsWithItsVersion() async throws {
        try await store.save(Self.dinner(note: "x"), isNew: true)
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM pending_mutations")
            try db.execute(sql: "UPDATE expenses SET version = 4")
        }
        try await store.save(Self.dinner(title: "Lẩu", note: nil, version: 4), isNew: false)

        let fetched = try await database.writer.read { try PendingMutation.fetchOne($0) }
        let row = try XCTUnwrap(fetched)
        XCTAssertEqual(row.op, "update")
        XCTAssertEqual(row.baseVersion, 4)
        XCTAssertEqual(Set(row.payloadObject.keys), ["title", "note"]) // shares unchanged → not sent
        XCTAssertTrue(row.payloadObject["note"] is NSNull) // cleared → explicit null
    }

    func testChangingTheSplitSendsPayersSplitsAndMethodTogether() {
        var after = Self.dinner()
        after.splitMethod = .equal
        let changes = ExpenseBody.changes(from: ExpenseBody.create(Self.dinner()), to: ExpenseBody.create(after))
        XCTAssertEqual(Set(changes.keys), ["payers", "split_method", "splits"])
    }

    func testTransferIsSentAsExactToItsReceiver() throws {
        var transfer = Self.dinner()
        transfer.kind = .transfer
        transfer.category = nil
        transfer.splitMethod = .equal
        transfer.splits = [ExpenseShare(memberId: MemberID("m2"), amount: 900_000, amountBase: 900_000)]
        let body = try ExpenseBody.decode(Components.Schemas.ExpenseCreate.self, ExpenseBody.create(transfer))
        XCTAssertEqual(body.splitMethod, .exact)
        XCTAssertEqual(body.splits.map(\.memberId), ["m2"])
        XCTAssertEqual(body.splits.first?.inputValue?.value1, "900000")
        XCTAssertEqual(body.category, .other)
    }

    func testDeletingAnUnsentExpenseForgetsItAndItsQueue() async throws {
        try await store.save(Self.dinner(), isNew: true)
        try await store.delete(ExpenseID("e1"))
        let counts = try await database.writer.read { db in
            (try PendingMutation.fetchCount(db), try ExpenseRow.fetchCount(db), try SplitRow.fetchCount(db))
        }
        XCTAssertEqual(counts.0, 0)
        XCTAssertEqual(counts.1, 0)
        XCTAssertEqual(counts.2, 0)
    }

    func testServerApplyKeepsNewerAndSetsHasExpenses() async throws {
        let handler = ExpenseSyncHandler()
        let json = """
            {"seq": 7, "entity": "expenses", "op": "upsert", "id": "e9", "version": 2, "data": {
              "id": "e9", "trip_id": "t1", "kind": "expense", "title": "Cà phê", "amount": 60000, "currency": "VND",
              "fx_rate": "1", "amount_base": 60000, "category": "coffee", "spent_at": "2026-12-12T02:00:00Z",
              "split_method": "equal", "payers": [{"member_id": "m1", "amount": 60000, "amount_base": 60000}],
              "splits": [{"member_id": "m1", "amount": 30000, "amount_base": 30000},
                         {"member_id": "m2", "amount": 30000, "amount_base": 30000}],
              "created_by_member_id": "m1", "created_at": "2026-12-12T02:00:00Z", "updated_at": "2026-12-12T02:00:00Z",
              "version": 2}}
            """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let change = try decoder.decode(Components.Schemas.ChangeItem.self, from: Data(json.utf8))
        try await database.writer.write { try handler.apply(change, tripId: "t1", snapshot: false, db: $0) }

        let expenses = await firstValue(store.observeExpenses(TripID("t1")))
        XCTAssertEqual(expenses?.map(\.title), ["Cà phê"])
        XCTAssertEqual(expenses?.first?.splits.map(\.amountBase), [30_000, 30_000])

        let hasExpenses = try await database.writer.read { try TripRow.withExpenses($0).contains("t1") }
        XCTAssertTrue(hasExpenses)
    }

    private func firstValue<T: Sendable>(_ stream: AsyncStream<T>) async -> T? {
        for await value in stream { return value }
        return nil
    }
}
