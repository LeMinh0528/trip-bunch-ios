import DesignSystem
import FeatureUpdate
import SwiftUI

/// Switches the whole navigation: SCR-030 gate › onboarding (no session) › main tabs.
struct RootView: View {
    @ObservedObject var app: AppModel
    let navigator: AppNavigator

    var body: some View {
        Group {
            if app.forceUpdate {
                // Replaces every stack; no back (SCR-030).
                updateView(.forceUpdate, dependencies: navigator.updateDependencies)
            } else {
                switch app.session {
                case .loading: LoadingState().frame(maxWidth: .infinity, maxHeight: .infinity).background(AppColor.background)
                case .signedOut:
                    RouterStack(
                        router: app.onboardingRouter,
                        root: navigator.view(.auth(.onboarding(inviteToken: app.pendingInviteToken)), router: app.onboardingRouter),
                        navigator: navigator
                    )
                case .signedIn: MainTabView(app: app, navigator: navigator)
                }
            }
        }
        .preferredColorScheme(app.colorScheme)
        .task { await app.observe() }
        .onOpenURL { app.handle(url: $0) }
    }
}
