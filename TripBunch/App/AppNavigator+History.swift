import AppComposition
import CoreModel
import FeatureHistory
import SwiftUI

/// FeatureHistory wired into the App: its dependencies from the container, its navigation closures, its route's view.
extension AppNavigator {
    func history(_ route: HistoryRoute, router: Router) -> AnyView {
        AnyView(historyView(route, dependencies: historyDependencies, navigation: historyNavigation(router)))
    }

    private var historyDependencies: HistoryDependencies {
        HistoryDependencies(
            loadHistory: container.loadHistory, observeTripMembers: container.observeTripMembers,
            connectivity: container.connectivity
        )
    }

    private func historyNavigation(_ router: Router) -> HistoryNavigation {
        HistoryNavigation(
            openExpense: { router.push(.expense(.detail($0, ExpenseID($1)))) },
            openSettlements: { showTrip($0, tab: .expenses, from: router) },
            openMembers: { showTrip($0, tab: .members, from: router) },
            openPlace: { router.push(.itinerary(.place($0, PlaceID($1)))) }
        )
    }
}
