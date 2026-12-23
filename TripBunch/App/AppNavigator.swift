import AppComposition
import CoreModel
import FeatureTrips
import SwiftUI

/// Maps `AppRoute` to feature views and connects cross-feature navigation by closures (CODING_RULES §2.1).
/// Adding a feature: its `AppRoute` case, one line below, and an `AppNavigator+<Feature>.swift`.
@MainActor
struct AppNavigator {
    let container: AppContainer
    let app: AppModel

    /// One line per feature: each `AppNavigator+<Feature>.swift` builds that feature's dependencies, navigation and view.
    func view(_ route: AppRoute, router: Router) -> AnyView {
        switch route {
        case .auth(let route): auth(route, router: router)
        case .trips(let route): trips(route, router: router)
        case .itinerary(let route): itinerary(route, router: router)
        case .expense(let route): expense(route, router: router)
        case .members(let route): members(route, router: router)
        case .history(let route): history(route, router: router)
        case .stats(let route): stats(route, router: router)
        case .sync(let route): sync(route, router: router)
        }
    }

    /// Detail of a trip with a given tab (and its chat room up), replacing an existing detail of that trip in the tab
    /// stack if any.
    /// ponytail: a replacement equal to the route already there changes nothing (e.g. a second chat banner while that
    /// trip detail was opened by the first one); give the route a nonce if that matters.
    func showTrip(_ tripId: TripID, tab: TripTab, openChat: Bool = false, from router: Router) {
        let base = router.base
        base.dismissModal()
        if let index = base.path.lastIndex(where: {
            if case .trips(.detail(let id, _, _, _)) = $0 { return id == tripId }
            return false
        }) {
            base.path = Array(base.path.prefix(index)) + [.trips(.detail(tripId, tab: tab, openChat: openChat))]
        } else {
            base.path.append(.trips(.detail(tripId, tab: tab, openChat: openChat)))
        }
    }
}
