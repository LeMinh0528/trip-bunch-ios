import AppComposition
import CoreModel
import DesignSystem
import FeatureAuth
import FeatureExpense
import FeatureHistory
import FeatureItinerary
import FeatureMembers
import FeatureStats
import FeatureSync
import FeatureTrips
import SwiftUI

/// Maps `AppRoute` to feature views and connects cross-feature navigation by closures (CODING_RULES §2.1).
@MainActor
struct AppNavigator {
    let container: AppContainer
    let app: AppModel

    func view(_ route: AppRoute, router: Router) -> AnyView {
        switch route {
        case .auth(let route): AnyView(authView(route, dependencies: authDependencies, navigation: authNavigation(router)))
        case .trips(let route):
            AnyView(tripsView(route, dependencies: tripsDependencies(router), navigation: tripsNavigation(router)))
        case .itinerary(let route):
            AnyView(itineraryView(route, dependencies: itineraryDependencies, navigation: itineraryNavigation(router)))
        case .expense(let route):
            AnyView(expenseView(route, dependencies: expenseDependencies, navigation: expenseNavigation(router)))
        case .members(let route):
            AnyView(membersView(route, dependencies: membersDependencies, navigation: membersNavigation(router)))
        case .history(let route):
            AnyView(historyView(route, dependencies: historyDependencies, navigation: historyNavigation(router)))
        case .stats(let route):
            AnyView(statsView(route, dependencies: statsDependencies, navigation: StatsNavigation { tripId in
                router.push(.expense(.stats(tripId)))
            }))
        case .sync(let route):
            AnyView(syncView(route, dependencies: syncDependencies, navigation: syncNavigation(router)))
        }
    }

    /// Detail of a trip with a given tab, replacing an existing detail of that trip in the tab stack if any.
    func showTrip(_ tripId: TripID, tab: TripTab, from router: Router) {
        let base = router.base
        base.dismissModal()
        if let index = base.path.lastIndex(where: {
            if case .trips(.detail(let id, _, _)) = $0 { return id == tripId }
            return false
        }) {
            base.path = Array(base.path.prefix(index)) + [.trips(.detail(tripId, tab: tab))]
        } else {
            base.path.append(.trips(.detail(tripId, tab: tab)))
        }
    }
}
