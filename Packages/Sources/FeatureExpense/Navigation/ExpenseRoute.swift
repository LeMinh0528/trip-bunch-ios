import CoreModel
import ExpenseDomain
import ItineraryDomain
import SettlementDomain
import SwiftUI
import TripDomain

/// Public entry of FeatureExpense: route enum + view builder. Everything else is internal.
public enum ExpenseRoute: Hashable, Sendable {
    /// SCR-010 body, embedded under the SCR-028 band (no header).
    case tab(TripID)
    /// SCR-011: create (`expenseId == nil`, optional prefill) or edit (also rejected drafts from SCR-025).
    case form(TripID, expenseId: ExpenseID?, prefill: ExpensePrefill?)
    /// SCR-012.
    case detail(TripID, ExpenseID)
    /// SCR-013.
    case stats(TripID)
    /// SCR-014.
    case balance(TripID, MemberID)
    /// "Khoản dự kiến" sheet; `dayId` filters it when opened from an itinerary day chip (SCR-005).
    case plannedBudget(TripID, dayId: DayID?)
}

/// "Ghi chi" prefill from a planned cost line (FR-MAP-23).
public struct ExpensePrefill: Hashable, Sendable {
    public let title: String
    public let amount: Money
    public let category: ExpenseCategory

    public init(title: String, amount: Money, category: ExpenseCategory) {
        self.title = String(title.prefix(100))
        self.amount = amount
        self.category = category
    }
}

/// What the expense screens read and write; built by the App from `AppContainer` (use cases are built there).
public struct ExpenseDependencies {
    let trips: any TripRepository
    let expenses: any ExpenseRepository
    let connectivity: any Connectivity
    let observeTripMembers: ObserveTripMembersUseCase
    let observeTripExpenses: ObserveTripExpensesUseCase
    let observeBreakdown: ObserveBalanceBreakdownUseCase
    let observePlannedBudget: ObservePlannedBudgetUseCase
    let saveExpense: SaveExpenseUseCase
    let deleteExpense: DeleteExpenseUseCase
    let revisions: GetExpenseRevisionsUseCase
    let stats: GetExpenseStatsUseCase
    let requestReport: RequestTripReportUseCase
    let resolveFxRate: ResolveDefaultFxRateUseCase
    let exportCsv: ExportTripCsvUseCase
    let changeStatus: ChangeTripStatusUseCase
    let markPaid: MarkSettlementPaidUseCase
    let unmarkPaid: UnmarkSettlementPaidUseCase

    public init(
        trips: any TripRepository, expenses: any ExpenseRepository, connectivity: any Connectivity,
        observeTripMembers: ObserveTripMembersUseCase, observeTripExpenses: ObserveTripExpensesUseCase,
        observeBreakdown: ObserveBalanceBreakdownUseCase, observePlannedBudget: ObservePlannedBudgetUseCase,
        saveExpense: SaveExpenseUseCase, deleteExpense: DeleteExpenseUseCase, revisions: GetExpenseRevisionsUseCase,
        stats: GetExpenseStatsUseCase, requestReport: RequestTripReportUseCase, resolveFxRate: ResolveDefaultFxRateUseCase,
        exportCsv: ExportTripCsvUseCase, changeStatus: ChangeTripStatusUseCase, markPaid: MarkSettlementPaidUseCase,
        unmarkPaid: UnmarkSettlementPaidUseCase
    ) {
        self.trips = trips
        self.expenses = expenses
        self.connectivity = connectivity
        self.observeTripMembers = observeTripMembers
        self.observeTripExpenses = observeTripExpenses
        self.observeBreakdown = observeBreakdown
        self.observePlannedBudget = observePlannedBudget
        self.saveExpense = saveExpense
        self.deleteExpense = deleteExpense
        self.revisions = revisions
        self.stats = stats
        self.requestReport = requestReport
        self.resolveFxRate = resolveFxRate
        self.exportCsv = exportCsv
        self.changeStatus = changeStatus
        self.markPaid = markPaid
        self.unmarkPaid = unmarkPaid
    }
}

/// Every navigation out of a screen, including to other screens of this feature; the App owns the stacks.
public struct ExpenseNavigation {
    public var openForm: @MainActor (TripID, ExpenseID?, ExpensePrefill?) -> Void
    public var openDetail: @MainActor (TripID, ExpenseID) -> Void
    public var openStats: @MainActor (TripID) -> Void
    public var openBalance: @MainActor (TripID, MemberID) -> Void
    /// SCR-025 focused on the trip (rejected item).
    public var openSyncStatus: @MainActor (TripID) -> Void
    /// SCR-007 edit of a budget item (Owner, from the planned budget sheet).
    public var openBudgetItem: @MainActor (TripID, PlaceID) -> Void
    /// Pops / dismisses the current route (form saved, expense deleted, sheet closed).
    public var close: @MainActor () -> Void

    public init(
        openForm: @escaping @MainActor (TripID, ExpenseID?, ExpensePrefill?) -> Void,
        openDetail: @escaping @MainActor (TripID, ExpenseID) -> Void,
        openStats: @escaping @MainActor (TripID) -> Void,
        openBalance: @escaping @MainActor (TripID, MemberID) -> Void,
        openSyncStatus: @escaping @MainActor (TripID) -> Void,
        openBudgetItem: @escaping @MainActor (TripID, PlaceID) -> Void,
        close: @escaping @MainActor () -> Void
    ) {
        self.openForm = openForm
        self.openDetail = openDetail
        self.openStats = openStats
        self.openBalance = openBalance
        self.openSyncStatus = openSyncStatus
        self.openBudgetItem = openBudgetItem
        self.close = close
    }
}

@MainActor @ViewBuilder
public func expenseView(
    _ route: ExpenseRoute, dependencies d: ExpenseDependencies, navigation: ExpenseNavigation
) -> some View {
    switch route {
    case .tab(let tripId):
        ExpenseTabView(
            viewModel: ExpenseTabViewModel(
                tripId: tripId, observeTripExpenses: d.observeTripExpenses, observePlannedBudget: d.observePlannedBudget,
                connectivity: d.connectivity, changeStatus: d.changeStatus, markPaid: d.markPaid, unmarkPaid: d.unmarkPaid,
                exportCsv: d.exportCsv, expenses: d.expenses
            ),
            navigation: navigation
        )
    case .form(let tripId, let expenseId, let prefill):
        ExpenseFormView(
            viewModel: ExpenseFormViewModel(
                tripId: tripId, expenseId: expenseId, prefill: prefill, observeTripMembers: d.observeTripMembers,
                trips: d.trips, expenses: d.expenses, resolveFxRate: d.resolveFxRate, saveExpense: d.saveExpense
            ),
            navigation: navigation
        )
    case .detail(let tripId, let expenseId):
        ExpenseDetailView(
            viewModel: ExpenseDetailViewModel(
                tripId: tripId, expenseId: expenseId, observeTripMembers: d.observeTripMembers, expenses: d.expenses,
                connectivity: d.connectivity, revisions: d.revisions, deleteExpense: d.deleteExpense
            ),
            navigation: navigation
        )
    case .stats(let tripId):
        ExpenseStatsView(viewModel: ExpenseStatsViewModel(
            tripId: tripId, observeTripExpenses: d.observeTripExpenses, connectivity: d.connectivity, stats: d.stats,
            requestReport: d.requestReport, exportCsv: d.exportCsv
        ))
    case .balance(let tripId, let memberId):
        BalanceBreakdownView(
            viewModel: BalanceBreakdownViewModel(
                tripId: tripId, memberId: memberId, observeTripMembers: d.observeTripMembers,
                observeBreakdown: d.observeBreakdown
            ),
            navigation: navigation
        )
    case .plannedBudget(let tripId, let dayId):
        PlannedBudgetView(
            viewModel: PlannedBudgetViewModel(
                tripId: tripId, dayId: dayId, trips: d.trips, observePlannedBudget: d.observePlannedBudget
            ),
            tripId: tripId, navigation: navigation
        )
    }
}
