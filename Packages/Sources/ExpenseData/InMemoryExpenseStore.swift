import CoreModel
import ExpenseDomain
import Foundation
import Money
import Sync

/// In-memory expenses; writes go through the placeholder outbox. Server reads (stats, revisions, report, /me/stats)
/// are computed locally. ponytail: placeholder until API + GRDB.
actor InMemoryExpenseStore: ExpenseRepository {
    private let expenses = Broadcast(ExpenseSeed.expenses())
    private let outbox: PlaceholderOutbox
    private var statsCache: [String: SpendingOverview] = [:]

    init(outbox: PlaceholderOutbox) { self.outbox = outbox }

    nonisolated func observeExpenses(_ tripId: TripID) -> AsyncStream<[Expense]> {
        // TODO(api): listExpenses + delta pull (getTripChanges)
        combineLatest(expenses.stream(), outbox.observeEntityStatuses()).mapStream { all, states in
            all.filter { $0.tripId == tripId }.map { expense in
                var copy = expense
                copy.syncStatus = states[expense.id.rawValue]?.status ?? .synced
                copy.rejectReason = states[expense.id.rawValue]?.rejectReason
                return copy
            }
        }
        .removeDuplicates()
    }

    nonisolated func observeExpense(_ id: ExpenseID) -> AsyncStream<Expense?> {
        // TODO(api): getExpense
        combineLatest(expenses.stream(), outbox.observeEntityStatuses()).mapStream { all, states in
            guard var expense = all.first(where: { $0.id == id }) else { return nil }
            expense.syncStatus = states[id.rawValue]?.status ?? .synced
            expense.rejectReason = states[id.rawValue]?.rejectReason
            return expense
        }
        .removeDuplicates()
    }

    func save(_ expense: Expense, isNew: Bool) async throws {
        // TODO(api): createExpense / updateExpense via the outbox
        expenses.update { list in
            if let index = list.firstIndex(where: { $0.id == expense.id }) {
                var updated = expense
                updated.version = list[index].version + 1
                list[index] = updated
            } else {
                list.append(expense)
            }
        }
        outbox.enqueue(tripId: expense.tripId, entity: .expense, entityId: expense.id.rawValue, label: expense.title,
                       operation: isNew ? .create : .update)
    }

    func delete(_ id: ExpenseID) async throws {
        // TODO(api): deleteExpense via the outbox
        let removed = expenses.update { list -> Expense? in
            guard let index = list.firstIndex(where: { $0.id == id }) else { return nil }
            return list.remove(at: index)
        }
        if let removed {
            outbox.enqueue(tripId: removed.tripId, entity: .expense, entityId: id.rawValue, label: removed.title, operation: .delete)
        }
    }

    func revisions(_ id: ExpenseID) async throws -> [ExpenseRevision] {
        // TODO(api): listExpenseRevisions
        await simulatedLatency()
        guard id.rawValue == "exp-dalat-cafe" else { return [] }
        return [ExpenseRevision(
            version: 2, actorName: "Minh", createdAt: PlaceholderSeed.instant(days: -1, hour: 20, minute: 15),
            changes: [ExpenseRevision.Change(field: "amount", old: "20 USD", new: "25 USD")]
        )]
    }

    func stats(_ tripId: TripID) async throws -> ExpenseStats {
        // TODO(api): getExpenseStats
        await simulatedLatency()
        let list = expenses.current.filter { $0.tripId == tripId && !$0.isTransfer }
        let timeZone = PlaceholderSeed.tripTimeZone
        let byCategory = Dictionary(grouping: list) { $0.category ?? .other }
            .map { ExpenseStats.CategoryTotal(category: $0.key, amountBase: $0.value.reduce(0) { $0 + $1.amountBase }) }
            .sorted { $0.amountBase > $1.amountBase }
        let byDay = Dictionary(grouping: list) { LocalDate($0.spentAt, in: timeZone) }
            .map { ExpenseStats.DayTotal(date: $0.key, amountBase: $0.value.reduce(0) { $0 + $1.amountBase }) }
            .sorted { $0.date < $1.date }
        // "Theo người" = what each member paid (SCR-013).
        var shares: [MemberID: Int64] = [:]
        for expense in list { for payer in expense.payers { shares[payer.memberId, default: 0] += payer.amountBase } }
        return ExpenseStats(
            baseCurrency: .vnd,
            totalSpent: list.reduce(0) { $0 + $1.amountBase },
            expenseCount: list.count,
            memberCount: Set(list.flatMap { $0.splits.map(\.memberId) }).count,
            estimatedBudget: tripId == PlaceholderSeed.DaLat.trip ? 4_200_000 : nil,
            byCategory: byCategory,
            byDay: byDay,
            byMember: shares.map { ExpenseStats.MemberTotal(memberId: $0.key, displayName: ExpenseSeed.names[$0.key] ?? "", amountBase: $0.value) }
                .sorted { $0.amountBase > $1.amountBase }
        )
    }

    func requestReport(_ tripId: TripID) async throws -> ReportJob {
        // TODO(api): requestTripReport, then poll getTripReport until ready (link valid 24h)
        try await Task.sleep(nanoseconds: 2_000_000_000)
        guard let url = URL(string: "https://tripbunchapp.com/reports/\(tripId.rawValue).pdf") else { return ReportJob(status: .failed) }
        return ReportJob(status: .ready(url))
    }

    func myStats(period: StatsPeriod, anchor: LocalDate, weekStartsOn: Int) async throws -> SpendingOverview {
        // TODO(api): getMyStats (period, date, week_start)
        await simulatedLatency()
        let range = GetMySpendingUseCase.range(period: period, anchor: anchor, weekStartsOn: weekStartsOn)
        let overview = Self.overview(period: period, range: range, expenses: expenses.current)
        statsCache["\(period.rawValue)-\(range.lowerBound)"] = overview
        return overview
    }

    func cachedMyStats(period: StatsPeriod, anchor: LocalDate) async -> SpendingOverview? {
        statsCache.first { $0.key.hasPrefix(period.rawValue) && $0.value.start <= anchor && anchor <= $0.value.end }?.value
    }

    func referenceRate(_ currency: CurrencyCode, base: CurrencyCode) async throws -> (rate: DecimalNumber, asOf: LocalDate)? {
        // TODO(api): getFxReference (cached ≤ 1/day in fx_reference_rates)
        await simulatedLatency()
        guard base == .vnd, let rate = ExpenseSeed.referenceRates[currency.rawValue] else { return nil }
        return (rate, PlaceholderSeed.today)
    }

    /// What the server computes for `/me/stats`: only `kind = expense`, days in the trip timezone.
    private static func overview(period: StatsPeriod, range: ClosedRange<LocalDate>, expenses: [Expense]) -> SpendingOverview {
        let timeZone = PlaceholderSeed.tripTimeZone
        let inRange = expenses.filter { !$0.isTransfer && range.contains(LocalDate($0.spentAt, in: timeZone)) }
        let tripIds = Set(inRange.map(\.tripId))
        var rows: [SpendingOverview.TripRow] = []
        var buckets: [String: SpendingOverview.Bucket] = [:]
        var categories: [ExpenseCategory: Int64] = [:]
        var paidTotal: Int64 = 0, shareTotal: Int64 = 0, groupTotal: Int64 = 0, dayCount = 0
        for tripId in tripIds {
            guard let info = ExpenseSeed.trips[tripId] else { continue }
            let list = inRange.filter { $0.tripId == tripId }
            let paid = list.reduce(0) { $0 + $1.paidBase(by: info.me) }
            let share = list.reduce(0) { $0 + $1.shareBase(of: info.me) }
            let overlapStart = max(info.start, range.lowerBound), overlapEnd = min(info.end, range.upperBound)
            let days = overlapStart <= overlapEnd ? overlapStart.days(until: overlapEnd) + 1 : 0
            dayCount += days
            paidTotal += paid
            shareTotal += share
            groupTotal += list.reduce(0) { $0 + $1.amountBase }
            rows.append(SpendingOverview.TripRow(
                tripId: tripId, title: info.title, icon: info.icon, color: info.color, isFavorite: info.isFavorite,
                startDate: info.start, endDate: info.end, destinationName: info.destination, daysInPeriod: days,
                baseCurrency: .vnd, myPaid: paid, myShare: share
            ))
            for expense in list {
                let day = LocalDate(expense.spentAt, in: timeZone)
                let start = period == .year ? LocalDate(year: day.year, month: day.month, day: 1) : day
                let key = "\(start)"
                let previous = buckets[key]?.myPaid ?? 0
                buckets[key] = SpendingOverview.Bucket(start: start, currency: .vnd, myPaid: previous + expense.paidBase(by: info.me))
                categories[expense.category ?? .other, default: 0] += expense.shareBase(of: info.me)
            }
        }
        return SpendingOverview(
            period: period, start: range.lowerBound, end: range.upperBound,
            travel: SpendingOverview.Travel(
                tripCount: rows.count, dayCount: dayCount, destinationCount: Set(rows.compactMap(\.destinationName)).count,
                favoriteCount: rows.filter(\.isFavorite).count
            ),
            totals: rows.isEmpty ? [] : [SpendingOverview.CurrencyTotals(
                currency: .vnd, tripCount: rows.count, myPaid: paidTotal, myShare: shareTotal, tripTotal: groupTotal
            )],
            buckets: buckets.values.sorted { $0.start < $1.start },
            byCategory: categories.filter { $0.value > 0 }
                .map { SpendingOverview.CategoryShare(currency: .vnd, category: $0.key, myShare: $0.value) }
                .sorted { $0.myShare > $1.myShare },
            trips: rows.sorted { ($0.startDate ?? range.lowerBound) > ($1.startDate ?? range.lowerBound) },
            fetchedAt: Date()
        )
    }
}

public func makeExpenseRepository(outbox: PlaceholderOutbox) -> any ExpenseRepository {
    InMemoryExpenseStore(outbox: outbox)
}
