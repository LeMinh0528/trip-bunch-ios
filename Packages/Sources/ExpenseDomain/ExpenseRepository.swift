import CoreModel
import Foundation

/// Expenses are offline-capable (outbox); stats, revisions, reports and reference rates are online reads.
public protocol ExpenseRepository: Sendable {
    func observeExpenses(_ tripId: TripID) -> AsyncStream<[Expense]>
    func observeExpense(_ id: ExpenseID) -> AsyncStream<Expense?>
    /// An expense of the trip whose queued write hit 409 VERSION_CONFLICT and now shows the server's latest version
    /// (FR-SYNC-04): the screen says `sync_taken_latest`.
    func observeTakenLatest(_ tripId: TripID) -> AsyncStream<ExpenseID>
    func save(_ expense: Expense, isNew: Bool) async throws
    func delete(_ id: ExpenseID) async throws
    func revisions(_ id: ExpenseID) async throws -> [ExpenseRevision]
    func stats(_ tripId: TripID) async throws -> ExpenseStats
    func requestReport(_ tripId: TripID) async throws -> ReportJob
    /// `weekStartsOn`: Calendar weekday (1 = Sunday … 7 = Saturday) from the device setting.
    func myStats(period: StatsPeriod, anchor: LocalDate, weekStartsOn: Int) async throws -> SpendingOverview
    /// Last result for this period (≤ 12 cached, SCR-026), for offline.
    func cachedMyStats(period: StatsPeriod, anchor: LocalDate) async -> SpendingOverview?
    /// Reference rate 1 `currency` → `base` and its date; nil if none.
    func referenceRate(_ currency: CurrencyCode, base: CurrencyCode) async throws -> (rate: DecimalNumber, asOf: LocalDate)?
}
