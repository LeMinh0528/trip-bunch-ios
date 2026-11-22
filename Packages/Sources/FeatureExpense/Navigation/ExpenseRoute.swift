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

public struct ExpenseDependencies {
    let trips: any TripRepository
    let members: any MembersRepository
    let expenses: any ExpenseRepository
    let connectivity: any Connectivity
    let observeBalances: ObserveBalancesUseCase
    let observeBreakdown: ObserveBalanceBreakdownUseCase
    let observePlannedBudget: ObservePlannedBudgetUseCase
    let saveExpense: SaveExpenseUseCase
    let deleteExpense: DeleteExpenseUseCase
    let revisions: GetExpenseRevisionsUseCase
    let stats: GetExpenseStatsUseCase
    let requestReport: RequestTripReportUseCase
    let referenceRate: GetReferenceRateUseCase
    let changeStatus: ChangeTripStatusUseCase
    let markPaid: MarkSettlementPaidUseCase
    let unmarkPaid: UnmarkSettlementPaidUseCase

    /// Use cases are plain structs over the repositories, so they are assembled here.
    public init(
        trips: any TripRepository, members: any MembersRepository, expenses: any ExpenseRepository,
        settlements: any SettlementRepository, itinerary: any ItineraryRepository, connectivity: any Connectivity
    ) {
        self.trips = trips
        self.members = members
        self.expenses = expenses
        self.connectivity = connectivity
        let balances = ObserveBalancesUseCase(trips: trips, members: members, expenses: expenses, settlements: settlements)
        observeBalances = balances
        observeBreakdown = ObserveBalanceBreakdownUseCase(
            balances: balances, members: members, expenses: expenses, settlements: settlements
        )
        observePlannedBudget = ObservePlannedBudgetUseCase(trips: trips, members: members, itinerary: itinerary)
        saveExpense = SaveExpenseUseCase(expenses: expenses)
        deleteExpense = DeleteExpenseUseCase(expenses: expenses)
        revisions = GetExpenseRevisionsUseCase(expenses: expenses)
        stats = GetExpenseStatsUseCase(expenses: expenses)
        requestReport = RequestTripReportUseCase(expenses: expenses)
        referenceRate = GetReferenceRateUseCase(expenses: expenses)
        changeStatus = ChangeTripStatusUseCase(trips: trips)
        markPaid = MarkSettlementPaidUseCase(settlements: settlements)
        unmarkPaid = UnmarkSettlementPaidUseCase(settlements: settlements)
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
    _ route: ExpenseRoute, dependencies: ExpenseDependencies, navigation: ExpenseNavigation
) -> some View {
    switch route {
    case .tab(let tripId):
        ExpenseTabView(
            viewModel: ExpenseTabViewModel(tripId: tripId, dependencies: dependencies), navigation: navigation
        )
    case .form(let tripId, let expenseId, let prefill):
        ExpenseFormView(
            viewModel: ExpenseFormViewModel(
                tripId: tripId, expenseId: expenseId, prefill: prefill, dependencies: dependencies
            ),
            navigation: navigation
        )
    case .detail(let tripId, let expenseId):
        ExpenseDetailView(
            viewModel: ExpenseDetailViewModel(tripId: tripId, expenseId: expenseId, dependencies: dependencies),
            navigation: navigation
        )
    case .stats(let tripId):
        ExpenseStatsView(viewModel: ExpenseStatsViewModel(tripId: tripId, dependencies: dependencies))
    case .balance(let tripId, let memberId):
        BalanceBreakdownView(
            viewModel: BalanceBreakdownViewModel(tripId: tripId, memberId: memberId, dependencies: dependencies),
            navigation: navigation
        )
    case .plannedBudget(let tripId, let dayId):
        PlannedBudgetView(
            viewModel: PlannedBudgetViewModel(tripId: tripId, dayId: dayId, dependencies: dependencies),
            navigation: navigation
        )
    }
}
