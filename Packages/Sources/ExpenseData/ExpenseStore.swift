import CoreModel
import Database
import ExpenseDomain
import Foundation
import GRDB
import Money
import NetworkClient
import Sync

/// Expenses: GRDB is the source of truth (offline too), filled by delta pull (`ExpenseSyncHandler`). Create / edit /
/// delete are written offline: local rows + outbox row in one transaction (CODING_RULES §8.1), sent by `SyncEngine`.
/// Stats, revisions, the PDF report, `/me/stats` and reference rates are online reads (SCR-012/013/026).
actor ExpenseStore: ExpenseRepository {
    private let api: APIClient
    private let database: AppDatabase
    private let sync: SyncEngine
    private var statsCache: [String: SpendingOverview] = [:]
    private var reference: (day: LocalDate, rates: Components.Schemas.FxReference)?

    init(api: APIClient, database: AppDatabase, sync: SyncEngine) {
        self.api = api
        self.database = database
        self.sync = sync
    }

    // MARK: Reading

    nonisolated func observeExpenses(_ tripId: TripID) -> AsyncStream<[Expense]> {
        let rows = database.observe { db in try ExpenseLocal.fetch(db, filter: "trip_id = ?", arguments: [tripId.rawValue]) }
        return combineLatest(rows, sync.observeEntityStatuses()).mapStream { rows, states in
            rows.map { $0.row.domain(payers: $0.payers, splits: $0.splits, state: states[$0.row.id]) }
        }.removeDuplicates()
    }

    nonisolated func observeExpense(_ id: ExpenseID) -> AsyncStream<Expense?> {
        let rows = database.observe { db in try ExpenseLocal.fetch(db, filter: "id = ?", arguments: [id.rawValue]).first }
        return combineLatest(rows, sync.observeEntityStatuses()).mapStream { found, states in
            found.map { $0.row.domain(payers: $0.payers, splits: $0.splits, state: states[id.rawValue]) }
        }.removeDuplicates()
    }

    nonisolated func observeTakenLatest(_ tripId: TripID) -> AsyncStream<ExpenseID> {
        sync.takenLatest.stream().compactMapStream { event in
            guard let event, event.entity == .expense, event.tripId == tripId.rawValue else { return nil }
            return ExpenseID(event.entityId)
        }
    }

    // MARK: Offline writes

    func save(_ expense: Expense, isNew: Bool) async throws {
        try await database.writer.write { db in
            let after = ExpenseBody.create(expense)
            let old = try ExpenseRow.fetchOne(db, key: expense.id.rawValue)
            let row = ExpenseRow(expense, version: old?.version ?? 0, createdAt: old?.createdAt ?? Date())
            try row.save(db)
            try ExpenseLocal.replaceShares(
                row.id,
                payers: expense.payers.map { PayerRow(expenseId: row.id, memberId: $0.memberId.rawValue, amount: $0.amount, amountBase: $0.amountBase) },
                splits: expense.splits.map {
                    SplitRow(expenseId: row.id, memberId: $0.memberId.rawValue, inputValue: $0.inputValue?.description,
                             amount: $0.amount, amountBase: $0.amountBase)
                },
                db: db
            )
            try Self.enqueue(row: row, after: after, isNew: isNew || old == nil, before: old.map { Self.body(of: $0, db: db) }, db: db)
        }
        sync.kick(expense.tripId.rawValue)
    }

    func delete(_ id: ExpenseID) async throws {
        let tripId = try await database.writer.write { db -> String? in
            guard var row = try ExpenseRow.fetchOne(db, key: id.rawValue) else { return nil }
            let queued = PendingMutation.filter(sql: "entity = 'expense' AND entity_id = ? AND status = 'queued'", arguments: [row.id])
            if try queued.filter(sql: "op = 'create'").fetchCount(db) > 0 {
                // Never reached the server: forget it and its queued writes.
                try queued.deleteAll(db)
                try ExpenseLocal.remove(row.id, db: db)
                return nil
            }
            try queued.deleteAll(db) // a delete supersedes queued edits
            row.deletedAt = Date() // tombstone: hidden now, removed when the server accepts the delete
            try row.update(db)
            try PendingMutation.enqueue(db, tripId: row.tripId, entity: .expense, entityId: row.id, op: .delete,
                                        baseVersion: row.version, label: row.title)
            return row.tripId
        }
        if let tripId { sync.kick(tripId) }
    }

    /// Queues the write. A still-queued create or update of the same expense absorbs it: a second PATCH with the old
    /// base version would hit 409 against our own first one.
    private static func enqueue(row: ExpenseRow, after: [String: Any], isNew: Bool, before: [String: Any]?, db: GRDB.Database) throws {
        let queued = try PendingMutation
            .filter(sql: "entity = 'expense' AND entity_id = ? AND status = 'queued' AND op IN ('create', 'update')", arguments: [row.id])
            .order(sql: "created_at DESC, rowid DESC").fetchOne(db)
        if var queued, queued.op == SyncOperation.create.rawValue {
            queued.payload = try json(after.filter { !($0.value is NSNull) })
            queued.label = row.title
            return try queued.update(db)
        }
        if isNew {
            return try PendingMutation.enqueue(db, tripId: row.tripId, entity: .expense, entityId: row.id, op: .create,
                                               payload: after.filter { !($0.value is NSNull) }, label: row.title)
        }
        let changed = ExpenseBody.changes(from: before ?? [:], to: after)
        guard !changed.isEmpty else { return }
        if var queued {
            var payload = queued.payloadObject
            payload.merge(changed) { _, new in new }
            queued.payload = try json(payload)
            queued.label = row.title
            return try queued.update(db)
        }
        try PendingMutation.enqueue(db, tripId: row.tripId, entity: .expense, entityId: row.id, op: .update,
                                    payload: changed, baseVersion: row.version, label: row.title)
    }

    /// The request body of the expense as it is in the DB now (before this edit).
    private static func body(of row: ExpenseRow, db: GRDB.Database) -> [String: Any] {
        let shares = (try? ExpenseLocal.fetch(db, filter: "id = ?", arguments: [row.id]).first) ?? (row, [], [])
        return ExpenseBody.create(row.domain(payers: shares.payers, splits: shares.splits, state: nil))
    }

    private static func json(_ object: [String: Any]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
    }

    // MARK: Online reads

    func revisions(_ id: ExpenseID) async throws -> [ExpenseRevision] {
        let items = try await api.call { try await $0.listExpenseRevisions(path: .init(expenseId: id.rawValue)).ok.body.json.items }
        let names = await memberNames(tripId: items.first?.snapshot.value1.tripId)
        let ordered = items.sorted { $0.version < $1.version }
        // "từ → thành" = consecutive snapshots compared (FR-EXP-08); version 1 (the creation) has nothing to show.
        return zip(ordered, ordered.dropFirst()).map { old, new in
            ExpenseRevision(
                version: new.version, actorName: names[new.actorMemberId] ?? "", createdAt: new.createdAt,
                changes: Self.changes(old.snapshot.value1, new.snapshot.value1)
            )
        }
        .filter { !$0.changes.isEmpty }
        .reversed()
    }

    private static func changes(_ a: Components.Schemas.Expense, _ b: Components.Schemas.Expense) -> [ExpenseRevision.Change] {
        func money(_ e: Components.Schemas.Expense) -> String {
            "\(DecimalNumber(mantissa: e.amount, scale: Currency.exponent(CurrencyCode(e.currency)))) \(e.currency)"
        }
        var out: [ExpenseRevision.Change] = []
        if a.title != b.title { out.append(.init(field: "title", old: a.title, new: b.title)) }
        if a.amount != b.amount || a.currency != b.currency { out.append(.init(field: "amount", old: money(a), new: money(b))) }
        if a.category != b.category { out.append(.init(field: "category", old: a.category.rawValue, new: b.category.rawValue)) }
        if a.note != b.note { out.append(.init(field: "note", old: a.note ?? "", new: b.note ?? "")) }
        if a.spentAt != b.spentAt {
            out.append(.init(field: "spent_at", old: ExpenseBody.iso.string(from: a.spentAt), new: ExpenseBody.iso.string(from: b.spentAt)))
        }
        if a.payers != b.payers || a.splits != b.splits || a.splitMethod != b.splitMethod {
            out.append(.init(field: "split", old: a.splitMethod.rawValue, new: b.splitMethod.rawValue))
        }
        return out
    }

    func stats(_ tripId: TripID) async throws -> ExpenseStats {
        let s = try await api.call { try await $0.getExpenseStats(path: .init(tripId: tripId.rawValue)).ok.body.json }
        let names = await memberNames(tripId: tripId.rawValue)
        let local = (try? await database.writer.read { db in
            try ExpenseLocal.fetch(db, filter: "trip_id = ? AND kind = 'expense'", arguments: [tripId.rawValue])
        }) ?? []
        return ExpenseStats(
            baseCurrency: CurrencyCode(s.currency), totalSpent: s.totalSpent, expenseCount: local.count,
            memberCount: Set(local.flatMap { $0.splits.map(\.memberId) }).count,
            estimatedBudget: s.estimatedBudget.value1 > 0 ? s.estimatedBudget.value1 : nil,
            byCategory: s.byCategory.map {
                ExpenseStats.CategoryTotal(category: ExpenseCategory(rawValue: $0.category.rawValue) ?? .other, amountBase: $0.amount)
            }.sorted { $0.amountBase > $1.amountBase },
            byDay: s.byDay.compactMap { day in localDate(day.date.value1).map { ExpenseStats.DayTotal(date: $0, amountBase: day.amount) } }
                .sorted { $0.date < $1.date },
            byMember: s.byMember.map {
                ExpenseStats.MemberTotal(memberId: MemberID($0.memberId), displayName: names[$0.memberId] ?? "", amountBase: $0.amount)
            }.sorted { $0.amountBase > $1.amountBase }
        )
    }

    /// Starts the PDF job, then polls until it is ready (signed link valid 24h) or failed.
    func requestReport(_ tripId: TripID) async throws -> ReportJob {
        let job = try await api.call { try await $0.requestTripReport(path: .init(tripId: tripId.rawValue)).accepted.body.json.jobId }
        for _ in 0..<60 {
            try await Task.sleep(nanoseconds: 2_000_000_000)
            let status = try await api.call { try await $0.getTripReport(path: .init(jobId: job)).ok.body.json }
            switch status.status {
            case .processing: continue
            case .failed: return ReportJob(status: .failed)
            case .ready: return ReportJob(status: status.downloadUrl.flatMap(URL.init(string:)).map { .ready($0) } ?? .failed)
            }
        }
        return ReportJob(status: .failed)
    }

    func myStats(period: StatsPeriod, anchor: LocalDate, weekStartsOn: Int) async throws -> SpendingOverview {
        let range = GetMySpendingUseCase.range(period: period, anchor: anchor, weekStartsOn: weekStartsOn)
        let weekStart: Operations.GetMyStats.Input.Query.WeekStartPayload =
            [1: .sun, 2: .mon, 3: .tue, 4: .wed, 5: .thu, 6: .fri, 7: .sat][weekStartsOn] ?? .mon
        let periodQuery = Operations.GetMyStats.Input.Query.PeriodPayload(rawValue: period.rawValue) ?? .month
        let s = try await api.call {
            try await $0.getMyStats(query: .init(period: periodQuery, date: anchor.description, weekStart: weekStart)).ok.body.json
        }
        let overview = SpendingOverview(
            period: period, start: range.lowerBound, end: range.upperBound,
            travel: .init(tripCount: s.travel.tripCount, dayCount: s.travel.dayCount,
                          destinationCount: s.travel.destinationCount, favoriteCount: s.travel.favoriteCount),
            totals: s.totalsByCurrency.map {
                .init(currency: CurrencyCode($0.currency), tripCount: $0.tripCount, myPaid: $0.myPaid, myShare: $0.myShare, tripTotal: $0.tripTotal)
            },
            buckets: s.buckets.compactMap { b in
                localDate(b.start).map { SpendingOverview.Bucket(start: $0, currency: CurrencyCode(b.currency), myPaid: b.myPaid) }
            },
            byCategory: s.byCategory.map {
                .init(currency: CurrencyCode($0.currency), category: ExpenseCategory(rawValue: $0.category.rawValue) ?? .other, myShare: $0.myShare)
            },
            trips: s.trips.map {
                .init(
                    tripId: TripID($0.tripId), title: $0.title, icon: TripIconKey(rawValue: $0.icon.rawValue) ?? .plane,
                    color: TripColorKey(rawValue: $0.color.rawValue) ?? .blue, isFavorite: $0.isFavorite,
                    startDate: $0.startDate.flatMap { localDate($0.value1) }, endDate: $0.endDate.flatMap { localDate($0.value1) },
                    destinationName: $0.destinationName, daysInPeriod: $0.daysInPeriod, baseCurrency: CurrencyCode($0.baseCurrency),
                    myPaid: $0.myPaid, myShare: $0.myShare
                )
            },
            fetchedAt: Date()
        )
        statsCache["\(period.rawValue)-\(range.lowerBound)"] = overview
        if statsCache.count > 12, let oldest = statsCache.min(by: { $0.value.fetchedAt < $1.value.fetchedAt }) {
            statsCache[oldest.key] = nil // ≤ 12 cached periods (SCR-026)
        }
        return overview
    }

    func cachedMyStats(period: StatsPeriod, anchor: LocalDate) async -> SpendingOverview? {
        statsCache.first { $0.key.hasPrefix(period.rawValue) && $0.value.start <= anchor && anchor <= $0.value.end }?.value
    }

    /// 1 `currency` → `base` = per_usd(base) / per_usd(currency), 8 decimals (FR-TRIP-19); the table is fetched at most
    /// once per UTC day. ponytail: in memory only, so offline right after launch there is no reference rate.
    func referenceRate(_ currency: CurrencyCode, base: CurrencyCode) async throws -> (rate: DecimalNumber, asOf: LocalDate)? {
        let today = LocalDate(Date(), in: TimeZone(identifier: "UTC") ?? .current)
        if reference?.day != today {
            let table = try await api.call { try await $0.getFxReference().ok.body.json }
            reference = (today, table)
        }
        guard let table = reference?.rates, let asOf = localDate(table.asOf),
              let to = table.rates.additionalProperties[base.rawValue].flatMap({ Decimal(string: $0) }),
              let from = table.rates.additionalProperties[currency.rawValue].flatMap({ Decimal(string: $0) }), from > 0 else { return nil }
        var quotient = to / from, rounded = Decimal()
        NSDecimalRound(&rounded, &quotient, 8, .plain)
        return DecimalNumber(string: NSDecimalNumber(decimal: rounded).stringValue).map { ($0, asOf) }
    }

    // MARK: Helpers

    /// Shown names of a trip's members (`trip_members.display_name`, as the members screen shows them).
    private func memberNames(tripId: String?) async -> [String: String] {
        guard let tripId else { return [:] }
        let pairs = (try? await database.writer.read { db in
            try Row.fetchAll(db, sql: "SELECT id, display_name FROM trip_members WHERE trip_id = ?", arguments: [tripId])
                .map { ($0["id"] as String, $0["display_name"] as String) }
        }) ?? []
        return Dictionary(pairs, uniquingKeysWith: { a, _ in a })
    }
}

/// "YYYY-MM-DD".
func localDate(_ text: String) -> LocalDate? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return LocalDate(year: parts[0], month: parts[1], day: parts[2])
}

package func makeExpenseRepository(api: APIClient, database: AppDatabase, sync: SyncEngine) -> any ExpenseRepository {
    ExpenseStore(api: api, database: database, sync: sync)
}
