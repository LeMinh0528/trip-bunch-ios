import CoreModel
import SwiftUI
import UserDomain

/// SCR-002 mode: fresh sign-in (also after the Google session expired, error-states §4.1) or upgrading the current
/// guest while keeping its data.
public enum SignInMode: Hashable, Sendable {
    case signIn
    case upgrade
}

/// Public entry of FeatureAuth.
public enum AuthRoute: Hashable, Sendable {
    /// SCR-001 intro, shown once per install; "Bắt đầu" hands over to SCR-002.
    case onboarding
    /// SCR-002. `signIn` is the root of the signed-out UI (`inviteToken` set when opened from a
    /// join link without a session: shows the invite card); `upgrade` is presented modally with its own close button.
    case signIn(SignInMode, inviteToken: String? = nil)
    /// Guest name step, pushed from SCR-002 "Dùng thử không cần tài khoản".
    case guestName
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
    /// Onboarding "Bắt đầu": the App marks onboarding seen and replaces it with SCR-002.
    public var openSignIn: () -> Void
    /// SCR-002 "Dùng thử không cần tài khoản" → guest name step.
    public var openGuest: () -> Void
    /// A session now exists (guest created, signed in, upgraded). The App routes to SCR-016 when
    /// it holds an invite token, otherwise Home / the screen that opened the upgrade.
    public var finished: () -> Void
    /// Close of the modal upgrade screen.
    public var close: () -> Void

    public init(
        openSignIn: @escaping () -> Void, openGuest: @escaping () -> Void, finished: @escaping () -> Void,
        close: @escaping () -> Void
    ) {
        self.openSignIn = openSignIn
        self.openGuest = openGuest
        self.finished = finished
        self.close = close
    }
}

@MainActor @ViewBuilder
public func authView(_ route: AuthRoute, dependencies: AuthDependencies, navigation: AuthNavigation) -> some View {
    switch route {
    case .onboarding, .guestName:
        OnboardingView(
            viewModel: OnboardingViewModel(
                step: route == .guestName ? .guestName : .welcome, startGuest: dependencies.startGuest,
                connectivity: dependencies.connectivity
            ),
            navigation: navigation
        )
    case .signIn(let mode, let inviteToken):
        SignInView(
            viewModel: SignInViewModel(
                mode: mode, hasInvite: inviteToken != nil, signIn: dependencies.signIn, upgrade: dependencies.upgrade,
                connectivity: dependencies.connectivity
            ),
            navigation: navigation
        )
        // A link opened while this root is shown: new state with the invite card.
        .id(inviteToken)
    }
}
