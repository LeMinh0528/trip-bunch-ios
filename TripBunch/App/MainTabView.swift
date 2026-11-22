import DesignSystem
import FeatureSettings
import SwiftUI

/// Root tabs Home · Thống kê · Cài đặt, each with its own NavigationStack that keeps its state (MOBILE §4).
struct MainTabView: View {
    @ObservedObject var app: AppModel
    let navigator: AppNavigator

    var body: some View {
        TabView(selection: $app.selectedTab) {
            RouterStack(router: app.homeRouter, root: navigator.view(.trips(.list), router: app.homeRouter), navigator: navigator)
                .tabItem { Label(tr("nav_home"), systemImage: Icon.home) }
                .tag(AppModel.Tab.home)
            RouterStack(router: app.statsRouter, root: navigator.view(.stats(.overview), router: app.statsRouter), navigator: navigator)
                .tabItem { Label(tr("nav_stats"), systemImage: Icon.stats) }
                .tag(AppModel.Tab.stats)
            RouterStack(
                router: app.settingsRouter,
                root: AnyView(settingsView(.settings, dependencies: navigator.settingsDependencies, navigation: navigator.settingsNavigation)),
                navigator: navigator
            )
            .tabItem { Label(tr("nav_settings"), systemImage: Icon.settings) }
            .tag(AppModel.Tab.settings)
        }
        .tint(AppColor.primary)
        .onAppear(perform: openPendingInvite)
        .onChange(of: app.pendingInviteToken) { _ in openPendingInvite() }
    }

    /// A link opened while signed in goes straight to SCR-016 on the Home tab.
    private func openPendingInvite() {
        guard let token = app.pendingInviteToken else { return }
        app.pendingInviteToken = nil
        app.selectedTab = .home
        app.homeRouter.dismissModal()
        app.homeRouter.present(.members(.join(token: token)))
    }
}
