import AppComposition
import DesignSystem
import FeatureAuth
import SwiftUI
import UIKit

/// Switches the whole navigation: SCR-030 gate › SCR-001 onboarding (first run) / SCR-002 sign-in (no session or an
/// expired Google session) › main tabs.
struct RootView: View {
    @ObservedObject var app: AppModel
    let navigator: AppNavigator

    var body: some View {
        #if DEBUG
        if let preview = AppModel.debugPreview {
            preview.windowColorScheme(app.colorScheme).task { await app.observe() }
        } else {
            content
        }
        #else
        content
        #endif
    }

    private var content: some View {
        Group {
            if app.forceUpdate {
                // Replaces every stack; no back (SCR-030).
                navigator.update(.forceUpdate)
            } else {
                switch app.session {
                case .loading: LaunchSplash()
                case .signedOut:
                    let route: AuthRoute = app.onboardingSeen
                        ? .signIn(.signIn, inviteToken: app.pendingInviteToken) : .onboarding
                    RouterStack(
                        router: app.onboardingRouter, root: navigator.view(.auth(route), router: app.onboardingRouter),
                        navigator: navigator
                    )
                case .signedIn:
                    MainTabView(app: app, navigator: navigator)
                        .overlay { InAppBannerLayer(notifier: app.banners) }
                        .sessionAlerts(
                            auth: app.container.auth,
                            onGuestReset: { signIn in
                                app.goHome()
                                if signIn { app.homeRouter.present(.auth(.signIn(.upgrade))) }
                            }
                        )
                }
            }
        }
        .windowColorScheme(app.colorScheme)
        .task { await app.observe() }
        .task {
            await app.banners.run(
                app.container.observeInAppEvents(), isSignedIn: { app.session == .signedIn }, open: navigator.openBanner
            )
        }
        .onOpenURL { url in
            if !handleGoogleSignInURL(url) { app.handle(url: url) }
        }
    }
}

extension View {
    /// Settings › Giao diện (Theo hệ thống / Sáng / Tối): overrides the window's interface style, so sheets, covers
    /// and UIKit colours follow too. `preferredColorScheme(nil)` does not always return to the system style after
    /// a forced one; `.unspecified` on the window does.
    fileprivate func windowColorScheme(_ scheme: ColorScheme?) -> some View {
        let style: UIUserInterfaceStyle = switch scheme {
        case .light: .light
        case .dark: .dark
        default: .unspecified
        }
        return background(WindowStyleSetter(style: style))
    }
}

private struct WindowStyleSetter: UIViewRepresentable {
    let style: UIUserInterfaceStyle

    func makeUIView(context: Context) -> StyleView { StyleView() }

    func updateUIView(_ view: StyleView, context: Context) {
        view.style = style
        view.apply()
    }

    final class StyleView: UIView {
        var style: UIUserInterfaceStyle = .unspecified

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        func apply() {
            window?.overrideUserInterfaceStyle = style
        }
    }
}

/// Same picture as the launch screen (Info.plist `UILaunchScreen`) while the session loads, so the hand-off is
/// seamless: centred on the whole screen, not the safe area.
private struct LaunchSplash: View {
    var body: some View {
        ZStack {
            Color("SplashBackground")
            Image("SplashIcon").accessibilityHidden(true)
        }
        .ignoresSafeArea()
        .accessibilityElement()
        .accessibilityLabel("TripBunch")
    }
}
