import AppComposition
import FeatureStats
import SwiftUI

/// FeatureStats wired into the App: its dependencies from the container, its navigation closures, its route's view.
extension AppNavigator {
    func stats(_ route: StatsRoute, router: Router) -> AnyView {
        AnyView(statsView(route, dependencies: statsDependencies, navigation: statsNavigation(router)))
    }

    private var statsDependencies: StatsDependencies {
        StatsDependencies(getMySpending: container.getMySpending, connectivity: container.connectivity)
    }

    private func statsNavigation(_ router: Router) -> StatsNavigation {
        StatsNavigation(openTripStats: { router.push(.expense(.stats($0))) })
    }
}
