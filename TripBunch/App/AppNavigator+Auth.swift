import AppComposition
import FeatureAuth
import SwiftUI

/// FeatureAuth wired into the App: its dependencies from the container, its navigation closures, its route's view.
extension AppNavigator {
    func auth(_ route: AuthRoute, router: Router) -> AnyView {
        AnyView(authView(route, dependencies: authDependencies, navigation: authNavigation(router)))
    }

    private var authDependencies: AuthDependencies {
        AuthDependencies(
            startGuest: container.startGuest, signIn: container.signIn, upgrade: container.upgradeGuest,
            connectivity: container.connectivity
        )
    }

    private func authNavigation(_ router: Router) -> AuthNavigation {
        AuthNavigation(
            openSignIn: { router.push(.auth(.signIn(.signIn))) },
            // The root switches to the main UI when the session appears; an upgrade sheet just closes.
            finished: { router.parent?.dismissModal() },
            close: { router.close() }
        )
    }
}
