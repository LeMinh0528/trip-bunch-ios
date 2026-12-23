import CoreModel
import ExpenseDomain
import Foundation
import ItineraryDomain
import SettlementDomain
import TripDomain

struct ExpenseTabUiState: Equatable {
    enum Sheet: Equatable { case plannedBudget, categoryFilter, payerFilter }

    var isLoading = true
    var trip: Trip?
    var members: [TripMember] = []
    var expenses: [Expense] = []
    var balances: TripBalances?
    var plannedBudget: PlannedBudget?
    /// "Khoản dự kiến" sheet of the whole trip, built with `plannedBudget` and `trip`.
    var plannedBudgetSheet: PlannedBudgetSheetState?
    var filter = ExpenseFilter()
    var isOnline = true
    var showEndConfirm = false
    var isEnding = false
    /// Plan rows with a mark/unmark request in flight.
    var busyRows: Set<SettlementID> = []
    var sheet: Sheet?
    var csv: CsvFile?

    var me: MemberID? { trip?.myMemberId }
    var base: CurrencyCode { trip?.baseCurrency ?? .vnd }

    /// Owner, planning/ongoing, not archived (SCR-010 §1.1).
    var canEndTrip: Bool { trip?.canEnd ?? false }

    var canAddExpense: Bool { trip.map(ExpensePermissions.canAddExpense) ?? false }

    /// No expense yet (the plan is then empty too).
    var isEmpty: Bool { expenses.isEmpty }

    /// Expenses still waiting to sync: left out of the settlement if the trip ends now (`ext_end_confirm_unsynced`).
    var unsyncedCount: Int { expenses.filter { $0.syncStatus == .pending }.count }

    var filteredExpenses: [Expense] {
        guard let me else { return [] }
        return filter.apply(expenses, me: me)
    }

    /// "Mọi khoản chi" after the filters, grouped by day in the trip timezone, newest day first.
    var expenseDays: [ExpenseDayGroup] {
        guard let trip else { return [] }
        let grouped = Dictionary(grouping: filteredExpenses) { LocalDate($0.spentAt, in: trip.timeZone) }
        let today = trip.today()
        return grouped.keys.sorted(by: >).map { date in
            ExpenseDayGroup(date: date, title: ExpenseText.dayTitle(date, today: today), items: grouped[date] ?? [])
        }
    }

    func canMark(_ row: PlanRow) -> Bool {
        guard let trip else { return false }
        return SettlementPermissions.canMark(row, trip: trip, members: members)
    }
}

struct ExpenseDayGroup: Identifiable, Equatable {
    let date: LocalDate
    /// "Hôm nay · 13/12", "Hôm qua · 12/12", else "T6 11/12".
    let title: String
    let items: [Expense]
    var id: LocalDate { date }
}

enum ExpenseTabIntent {
    case endTripTapped, endTripConfirmed, endTripDismissed
    case addExpense
    case openExpense(Expense)
    case openMember(MemberID)
    case openMyBalance
    case openStats
    case openSyncStatus
    case markPaid(PlanRow)
    case unmarkPaid(PlanRow)
    case showSheet(ExpenseTabUiState.Sheet)
    case dismissSheet
    case setCategory(ExpenseCategory?)
    case setPayer(MemberID?)
    case toggleInvolvesMe
    case clearFilters
    case recordPlanned(PlannedBudget.Line)
    case openBudgetItem(PlaceID)
}

enum ExpenseTabUiEffect: Sendable {
    /// Info / E2 (not an error).
    case info(String)
    /// E3 failure.
    case snackbar(String)
    /// E3 of "Kết thúc hành trình", with "Thử lại".
    case endFailed(String)
    /// E4: the trip changed elsewhere (INVALID_TRANSITION).
    case rule(title: String, message: String)
    case openForm(ExpensePrefill?)
    case openDetail(ExpenseID)
    case openBalance(MemberID)
    case openStats
    case openSyncStatus
    case openBudgetItem(PlaceID)
}
