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
    var canEndTrip: Bool {
        guard let trip else { return false }
        return trip.isOwner && !trip.isArchived && (trip.status == .planning || trip.status == .ongoing)
    }

    var canAddExpense: Bool { trip.map(ExpensePermissions.canAdd) ?? false }

    /// No expense yet (the plan is then empty too).
    var isEmpty: Bool { expenses.isEmpty }

    /// Expenses still waiting to sync: left out of the settlement if the trip ends now (`ext_end_confirm_unsynced`).
    var unsyncedCount: Int { expenses.filter { $0.syncStatus == .pending }.count }

    var filteredExpenses: [Expense] {
        guard let me else { return [] }
        return filter.apply(expenses, me: me)
    }

    func canMark(_ row: PlanRow) -> Bool {
        guard let trip else { return false }
        return SettlementPermissions.canMark(row, trip: trip, members: members)
    }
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
    case snackbar(String)
    case openForm(ExpensePrefill?)
    case openDetail(ExpenseID)
    case openBalance(MemberID)
    case openStats
    case openSyncStatus
    case openBudgetItem(PlaceID)
}
