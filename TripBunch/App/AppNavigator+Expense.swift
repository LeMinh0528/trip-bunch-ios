import AppComposition
import FeatureExpense
import SwiftUI

/// FeatureExpense wired into the App: its dependencies from the container, its navigation closures, its route's view.
extension AppNavigator {
    func expense(_ route: ExpenseRoute, router: Router) -> AnyView {
        AnyView(expenseView(route, dependencies: expenseDependencies, navigation: expenseNavigation(router)))
    }

    private var expenseDependencies: ExpenseDependencies {
        let c = container
        return ExpenseDependencies(
            trips: c.trips, expenses: c.expenses, connectivity: c.connectivity,
            observeTripMembers: c.observeTripMembers, observeTripExpenses: c.observeTripExpenses,
            observeBreakdown: c.observeBalanceBreakdown, observePlannedBudget: c.observePlannedBudget,
            saveExpense: c.saveExpense, deleteExpense: c.deleteExpense, revisions: c.getExpenseRevisions,
            stats: c.getExpenseStats, requestReport: c.requestTripReport, resolveFxRate: c.resolveDefaultFxRate,
            exportCsv: c.exportTripCsv, changeStatus: c.changeTripStatus, markPaid: c.markSettlementPaid,
            unmarkPaid: c.unmarkSettlementPaid
        )
    }

    private func expenseNavigation(_ router: Router) -> ExpenseNavigation {
        ExpenseNavigation(
            openForm: { router.present(.expense(.form($0, expenseId: $1, prefill: $2))) },
            openDetail: { router.push(.expense(.detail($0, $1))) },
            openStats: { router.push(.expense(.stats($0))) },
            openBalance: { router.push(.expense(.balance($0, $1))) },
            openSyncStatus: { router.push(.sync(.status(focusTrip: $0))) },
            openBudgetItem: { router.present(.itinerary(.editItem($0, $1))) },
            close: { router.close() }
        )
    }
}
