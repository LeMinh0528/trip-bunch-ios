import SwiftUI

/// Public entry of FeatureUpdate (CODING_RULES §2.3): route enum + view builder. Everything else is internal.
public enum UpdateRoute: Hashable, Sendable {
    /// SCR-030: replaces the whole navigation, no way back.
    case forceUpdate
}

public struct UpdateDependencies {
    /// `itms-apps://apps.apple.com/app/id<appStoreId>`.
    let appStoreURL: URL

    public init(appStoreURL: URL) { self.appStoreURL = appStoreURL }
}

@MainActor @ViewBuilder
public func updateView(_ route: UpdateRoute, dependencies: UpdateDependencies) -> some View {
    switch route {
    case .forceUpdate:
        ForceUpdateView(viewModel: ForceUpdateViewModel(appStoreURL: dependencies.appStoreURL))
    }
}
