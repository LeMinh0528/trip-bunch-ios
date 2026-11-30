import AppComposition
import FeatureUpdate
import SwiftUI

/// FeatureUpdate wired into the App (the SCR-030 gate in `RootView`, not an `AppRoute`).
extension AppNavigator {
    func update(_ route: UpdateRoute) -> AnyView {
        AnyView(updateView(route, dependencies: UpdateDependencies(appStoreURL: container.appStoreURL)))
    }
}
