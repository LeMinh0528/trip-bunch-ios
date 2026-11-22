import CoreModel
import SwiftUI
import UserDomain

/// SCR-002 mode: fresh sign-in, or upgrading the current guest while keeping its data.
public enum SignInMode: Hashable, Sendable {
    case signIn
    case upgrade
}

/// Public entry of FeatureAuth.
public enum AuthRoute: Hashable, Sendable {
    /// SCR-001. `inviteToken` set when opened from a join link without a session (shows the invite card).
    case onboarding(inviteToken: String?)
    /// SCR-002. Pushed from onboarding (`signIn`) or presented modally (`upgrade`, has its own close button).
    case signIn(SignInMode)
}

public struct AuthDependencies {
    let startGuest: StartGuestSessionUseCase
    let signIn: SignInWithGoogleUseCase
    let upgrade: UpgradeGuestUseCase
    let connectivity: any Connectivity

    public init(
        startGuest: StartGuestSessionUseCase, signIn: SignInWithGoogleUseCase, upgrade: UpgradeGuestUseCase,
        connectivity: any Connectivity
    ) {
        self.startGuest = startGuest
        self.signIn = signIn
        self.upgrade = upgrade
        self.connectivity = connectivity
    }
}

public struct AuthNavigation {
    /// Onboarding "Đăng nhập" → SCR-002 (`signIn`).
    public var openSignIn: () -> Void
    /// A session now exists (guest created, signed in, upgraded). The App routes to SCR-016 when it holds
    /// an invite token, otherwise Home / the screen that opened the upgrade.
    public var finished: () -> Void
    /// Close of the modal upgrade screen.
    public var close: () -> Void

    public init(openSignIn: @escaping () -> Void, finished: @escaping () -> Void, close: @escaping () -> Void) {
        self.openSignIn = openSignIn
        self.finished = finished
        self.close = close
    }
}

@MainActor @ViewBuilder
public func authView(_ route: AuthRoute, dependencies: AuthDependencies, navigation: AuthNavigation) -> some View {
    switch route {
    case .onboarding(let inviteToken):
        OnboardingView(
            viewModel: OnboardingViewModel(
                hasInvite: inviteToken != nil, startGuest: dependencies.startGuest, connectivity: dependencies.connectivity
            ),
            navigation: navigation
        )
    case .signIn(let mode):
        SignInView(
            viewModel: SignInViewModel(
                mode: mode, signIn: dependencies.signIn, upgrade: dependencies.upgrade, connectivity: dependencies.connectivity
            ),
            navigation: navigation
        )
    }
}
