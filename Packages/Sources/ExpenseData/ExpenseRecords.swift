import CoreModel
import Database
import ExpenseDomain
import Foundation
import GRDB
import NetworkClient
import Sync

// MARK: Rows (LOCAL_DATA_MODEL §12; columns = openapi JSON names)

struct ExpenseRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "expenses"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var id, tripId, kind, title: String
    var amount: Int64
    var currency: String
    /// Decimal as text, never a float (CODING_RULES §6.1).
    var fxRate: String
    var fxSource: String?
    var amountBase: Int64
    var category: String
    var spentAt: Date
    var splitMethod: String
    var note: String?
    var createdByMemberId: String
    var createdAt, updatedAt: Date
    var deletedAt: Date?
    var version: Int

    init(_ e: Components.Schemas.Expense) {
        id = e.id
        tripId = e.tripId
        kind = e.kind.rawValue
        title = e.title
        amount = e.amount
        currency = e.currency
        fxRate = e.fxRate
        fxSource = e.fxSource?.value1.rawValue
        amountBase = e.amountBase
        category = e.category.rawValue
        spentAt = e.spentAt
        splitMethod = e.splitMethod.rawValue
        note = e.note
        createdByMemberId = e.createdByMemberId
        createdAt = e.createdAt
        updatedAt = e.updatedAt
        deletedAt = e.deletedAt
        version = e.version
    }

    /// The optimistic row of a local write; `version` stays the server's (base of the next update), 0 when new.
    init(_ e: Expense, version: Int, createdAt: Date) {
        id = e.id.rawValue
        tripId = e.tripId.rawValue
        kind = e.kind.rawValue
        title = e.title
        amount = e.amount.amount
        currency = e.amount.currency.rawValue
        fxRate = e.fxRate.description
        fxSource = ExpenseRow.apiSource(e.fxSource)
        amountBase = e.amountBase
        category = (e.category ?? .other).rawValue
        spentAt = e.spentAt
        splitMethod = e.splitMethod.rawValue
        note = e.note
        createdByMemberId = e.createdBy.rawValue
        self.createdAt = createdAt
        updatedAt = Date()
        deletedAt = nil
        self.version = version
    }

    static func apiSource(_ source: FxSource) -> String? {
        switch source {
        case .sameCurrency: nil
        case .trip: "trip"
        case .reference: "reference"
        case .manual: "manual"
        }
    }

    func domain(payers: [PayerRow], splits: [SplitRow], state: EntitySyncState?) -> Expense {
        let kind = ExpenseKind(rawValue: kind) ?? .expense
        let source: FxSource = switch fxSource {
        case "trip": .trip
        // ponytail: the API keeps no reference date; the day the expense was written stands in for it.
        case "reference": .reference(LocalDate(createdAt, in: TimeZone(identifier: "UTC") ?? .current))
        case "manual": .manual
        default: .sameCurrency
        }
        return Expense(
            id: ExpenseID(id), tripId: TripID(tripId), kind: kind, title: title, amount: Money(amount, CurrencyCode(currency)),
            fxRate: DecimalNumber(string: fxRate) ?? DecimalNumber(1), fxSource: source, amountBase: amountBase,
            category: kind == .transfer ? nil : ExpenseCategory(rawValue: category) ?? .other, spentAt: spentAt,
            // A transfer is sent as `exact` to its one receiver; the domain models it as an equal split of one.
            splitMethod: kind == .transfer ? .equal : SplitMethod(rawValue: splitMethod) ?? .equal,
            payers: payers.map { ExpenseShare(memberId: MemberID($0.memberId), amount: $0.amount, amountBase: $0.amountBase) },
            splits: splits.map {
                ExpenseShare(memberId: MemberID($0.memberId), inputValue: $0.inputValue.flatMap(DecimalNumber.init(string:)),
                             amount: $0.amount, amountBase: $0.amountBase)
            },
            note: note, createdBy: MemberID(createdByMemberId), version: version,
            syncStatus: state?.status ?? .synced, rejectReason: state?.rejectReason
        )
    }
}

struct PayerRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "expense_payers"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var expenseId, memberId: String
    var amount, amountBase: Int64
}

struct SplitRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "expense_splits"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var expenseId, memberId: String
    var inputValue: String?
    var amount, amountBase: Int64
}

// MARK: Request bodies (ExpenseCreate / ExpenseUpdate of openapi.yaml)

enum ExpenseBody {
    /// Every field of `ExpenseCreate` for `e`; an update sends the keys that differ (`changes`).
    static func create(_ e: Expense) -> [String: Any] {
        var body: [String: Any] = [
            "id": e.id.rawValue, "kind": e.kind.rawValue, "title": e.title, "amount": e.amount.amount,
            "currency": e.amount.currency.rawValue,
            // The API requires a category; a transfer has none in the product.
            "category": (e.category ?? .other).rawValue,
            "spent_at": iso.string(from: e.spentAt),
            "payers": e.payers.map { ["member_id": $0.memberId.rawValue, "amount": $0.amount] as [String: Any] },
            "note": e.note ?? NSNull(),
        ]
        if let source = ExpenseRow.apiSource(e.fxSource) {
            body["fx_rate"] = e.fxRate.description
            body["fx_source"] = source
        }
        if e.isTransfer {
            // FR-EXP-07: one payer (giver), one split (receiver) with `split_method = exact`.
            body["split_method"] = SplitMethod.exact.rawValue
            body["splits"] = e.splits.map { ["member_id": $0.memberId.rawValue, "input_value": String(e.amount.amount)] }
        } else {
            body["split_method"] = e.splitMethod.rawValue
            body["splits"] = e.splits.map { split -> [String: Any] in
                var item: [String: Any] = ["member_id": split.memberId.rawValue]
                if e.splitMethod != .equal, let value = split.inputValue { item["input_value"] = value.description }
                return item
            }
        }
        return body
    }

    /// Keys of `ExpenseUpdate` whose value changed; `payers` / `splits` / `split_method` always travel together
    /// (openapi `ExpenseUpdate`). A cleared note is `NSNull` (sent as explicit null).
    static func changes(from before: [String: Any], to after: [String: Any]) -> [String: Any] {
        let keys = ["title", "amount", "currency", "fx_rate", "fx_source", "category", "spent_at", "note"]
        var out: [String: Any] = [:]
        for key in keys where !same(before[key], after[key]) {
            // fx back to the base currency: the server derives rate 1, the field is simply not sent.
            if after[key] == nil { continue }
            out[key] = after[key]
        }
        let split = ["payers", "split_method", "splits"]
        if split.contains(where: { !same(before[$0], after[$0]) }) {
            for key in split { out[key] = after[key] }
        }
        return out
    }

    static func same(_ a: Any?, _ b: Any?) -> Bool {
        guard let a, let b else { return a == nil && b == nil }
        let encode = { (v: Any) in try? JSONSerialization.data(withJSONObject: [v], options: [.sortedKeys]) }
        return encode(a) == encode(b)
    }

    static func decode<T: Decodable>(_ type: T.Type, _ object: [String: Any]) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(type, from: JSONSerialization.data(withJSONObject: object))
    }

    nonisolated(unsafe) static let iso: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}

// MARK: Writing server data (LOCAL_DATA_MODEL §2)

enum ExpenseLocal {
    static func save(_ e: Components.Schemas.Expense, force: Bool, db: GRDB.Database) throws {
        guard e.deletedAt == nil else { return try remove(e.id, db: db) }
        if !force, let old = try ExpenseRow.fetchOne(db, key: e.id), e.version <= old.version { return }
        try ExpenseRow(e).save(db)
        try replaceShares(
            e.id,
            payers: e.payers.map { PayerRow(expenseId: e.id, memberId: $0.memberId, amount: $0.amount, amountBase: $0.amountBase) },
            splits: e.splits.map {
                SplitRow(expenseId: e.id, memberId: $0.memberId, inputValue: $0.inputValue?.value1, amount: $0.amount, amountBase: $0.amountBase)
            },
            db: db
        )
    }

    static func replaceShares(_ id: String, payers: [PayerRow], splits: [SplitRow], db: GRDB.Database) throws {
        try PayerRow.filter(sql: "expense_id = ?", arguments: [id]).deleteAll(db)
        try SplitRow.filter(sql: "expense_id = ?", arguments: [id]).deleteAll(db)
        for payer in payers { try payer.insert(db) }
        for split in splits { try split.insert(db) }
    }

    static func remove(_ id: String, db: GRDB.Database) throws {
        try ExpenseRow.deleteOne(db, key: id)
        try replaceShares(id, payers: [], splits: [], db: db)
    }

    static func clear(_ tripId: String, db: GRDB.Database) throws {
        for table in ["expense_payers", "expense_splits"] {
            try db.execute(sql: "DELETE FROM \(table) WHERE expense_id IN (SELECT id FROM expenses WHERE trip_id = ?)", arguments: [tripId])
        }
        try ExpenseRow.filter(sql: "trip_id = ?", arguments: [tripId]).deleteAll(db)
    }

    /// Live expenses matching `filter` (SQL on `expenses`) with their payers and splits, newest first.
    static func fetch(_ db: GRDB.Database, filter: String, arguments: StatementArguments) throws
        -> [(row: ExpenseRow, payers: [PayerRow], splits: [SplitRow])] {
        let rows = try ExpenseRow.filter(sql: "deleted_at IS NULL AND " + filter, arguments: arguments)
            .order(sql: "spent_at DESC, id").fetchAll(db)
        let ids = rows.map(\.id)
        guard !ids.isEmpty else { return [] }
        let marks = ids.map { _ in "?" }.joined(separator: ",")
        let payers = Dictionary(grouping: try PayerRow.filter(sql: "expense_id IN (\(marks))", arguments: StatementArguments(ids)).fetchAll(db),
                                by: \.expenseId)
        let splits = Dictionary(grouping: try SplitRow.filter(sql: "expense_id IN (\(marks))", arguments: StatementArguments(ids)).fetchAll(db),
                                by: \.expenseId)
        return rows.map { ($0, payers[$0.id] ?? [], splits[$0.id] ?? []) }
    }
}

// MARK: Sync handler (change entity `expenses`, outbox entity `expense`)

struct ExpenseSyncHandler: SyncHandler {
    let changeEntities: Set<Components.Schemas.ChangeEntity> = [.expenses]
    let mutationEntities: Set<SyncEntity> = [.expense]

    func apply(_ change: Components.Schemas.ChangeItem, tripId: String, snapshot: Bool, db: GRDB.Database) throws {
        switch (change.op, change.data) {
        case (.delete, _): try ExpenseLocal.remove(change.id, db: db)
        case (.upsert, .Expense(let expense)?): try ExpenseLocal.save(expense, force: snapshot, db: db)
        default: break // another shape: ignored, the next snapshot repairs it
        }
    }

    func clear(tripId: String, db: GRDB.Database) throws { try ExpenseLocal.clear(tripId, db: db) }

    func send(_ mutation: PendingMutation, api: APIClient) async throws -> @Sendable (GRDB.Database) throws -> Void {
        let id = mutation.entityId
        let clientAt = mutation.clientAt
        switch mutation.operation {
        case .create:
            let body = try ExpenseBody.decode(Components.Schemas.ExpenseCreate.self, mutation.payloadObject)
            let tripId = mutation.tripId
            let expense = try await api.call { client -> Components.Schemas.Expense in
                let output = try await client.createExpense(path: .init(tripId: tripId), headers: .init(xClientAt: clientAt), body: .json(body))
                if case .created(let created) = output { return try created.body.json }
                return try output.ok.body.json // same id sent again (FR-SYNC-20)
            }
            return { try ExpenseLocal.save(expense, force: true, db: $0) }
        case .update:
            var fields = mutation.payloadObject
            fields["version"] = mutation.baseVersion ?? 0
            let cleared = Set(fields.filter { $0.value is NSNull }.map(\.key))
            let body = try ExpenseBody.decode(Components.Schemas.ExpenseUpdate.self, fields)
            let expense = try await ExplicitNulls.$keys.withValue(cleared) {
                try await api.call { client in
                    try await client.updateExpense(path: .init(expenseId: id), headers: .init(xClientAt: clientAt), body: .json(body)).ok.body.json
                }
            }
            return { try ExpenseLocal.save(expense, force: true, db: $0) }
        case .delete:
            let version = mutation.baseVersion ?? 0
            do {
                _ = try await api.call { client in
                    try await client.deleteExpense(path: .init(expenseId: id), query: .init(version: version), headers: .init(xClientAt: clientAt)).noContent
                }
            } catch let error as AppError where error.code == .notFound {
                // Already gone on the server: the delete reached its goal.
            }
            return { try ExpenseLocal.remove(id, db: $0) }
        }
    }

    /// Dropped (discarded at SCR-025, or 409): the server's latest expense, or gone when it no longer exists.
    func reload(_ mutation: PendingMutation, api: APIClient, database: AppDatabase) async {
        let id = mutation.entityId
        do {
            let expense = try await api.call { try await $0.getExpense(path: .init(expenseId: id)).ok.body.json }
            try? await database.writer.write { try ExpenseLocal.save(expense, force: true, db: $0) }
        } catch let error as AppError where error.code == .notFound {
            try? await database.writer.write { try ExpenseLocal.remove(id, db: $0) }
        } catch {}
    }
}

package func makeExpenseSyncHandler() -> any SyncHandler { ExpenseSyncHandler() }
