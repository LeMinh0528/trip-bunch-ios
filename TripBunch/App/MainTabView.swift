import DesignSystem
import FeatureSettings
import SwiftUI
import UIKit

/// Root tabs Chuyến đi · Thống kê · Cài đặt, each with its own NavigationStack that keeps its state (MOBILE §4).
/// The three stacks stay alive in a ZStack (only the selected one is visible and reachable); the M3 navigation bar
/// is DesignSystem's floating `RootNavigationBar`, shown only while the selected stack is at its root (DESIGN "Navigation").
struct MainTabView: View {
    @ObservedObject var app: AppModel
    let navigator: AppNavigator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// Bar scrolled away (`hideOnScroll`); never with VoiceOver on.
    @State private var barScrolledAway = false
    @State private var keyboardShown = false
    @State private var bottomInset: CGFloat = 0
    /// Scroll position the next hide / show is measured from (a box: updating it must not redraw).
    @State private var scrollAnchor = ScrollAnchor()

    var body: some View {
        // The bar floats over the stacks (wireframe `.bottomnav`): each root screen gets a clear bottom inset of the
        // bar's height (inside its NavigationStack — an inset outside it never reached the roots), so lists scroll
        // under the bar and the FAB / snackbar sit above it. The bar itself stays 8pt above the system inset.
        ZStack(alignment: .bottom) {
            ZStack {
                tab(.home) {
                    RouterStack(router: app.homeRouter, root: clearsBar(.home, navigator.view(.trips(.list), router: app.homeRouter)), navigator: navigator)
                }
                tab(.stats) {
                    RouterStack(router: app.statsRouter, root: clearsBar(.stats, navigator.view(.stats(.overview), router: app.statsRouter)), navigator: navigator)
                }
                tab(.settings) {
                    RouterStack(
                        router: app.settingsRouter,
                        root: clearsBar(.settings, AnyView(settingsView(.settings, dependencies: navigator.settingsDependencies, navigation: navigator.settingsNavigation))),
                        navigator: navigator
                    )
                }
            }
            RootBar(router: router(for: app.selectedTab), selection: tabSelection, onRootChange: showBar)
                .padding(.horizontal, Tokens.Component.NavigationBar.marginHorizontal)
                .padding(.bottom, Spacing.sm)
                // Hidden: slides down by its height + bottom gap + system inset and fades (Reduce Motion: fade only).
                .offset(y: isBarHidden && !reduceMotion ? RootNavigationBar.clearance + bottomInset : 0)
                .opacity(isBarHidden ? 0 : 1)
                .allowsHitTesting(!isBarHidden)
                .accessibilityHidden(isBarHidden)
        }
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { bottomInset = proxy.safeAreaInsets.bottom }
                    .onChange(of: proxy.safeAreaInsets.bottom) { if !keyboardShown { bottomInset = $0 } }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardShown = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardShown = false }
        .onChange(of: app.selectedTab) { _ in showBar() }
        // Root switch: fade through short3 standard (kept with Reduce Motion — it is a fade).
        .animation(Motion.fade(), value: app.selectedTab)
        .tint(AppColor.primary)
        .onAppear(perform: openPendingInvite)
        .onChange(of: app.pendingInviteToken) { _ in openPendingInvite() }
    }

    private func tab<Content: View>(_ tab: AppModel.Tab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = app.selectedTab == tab
        return content()
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }

    /// Root screen of a tab: bottom safe area grown by the floating bar (content keeps scrolling under it — the inset
    /// stays while the bar is hidden, so the last row is still clear when it comes back). Its list reports its scroll.
    private func clearsBar(_ tab: AppModel.Tab, _ root: AnyView) -> AnyView {
        AnyView(root
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: RootNavigationBar.clearance).allowsHitTesting(false)
            }
            .environment(\.rootBarScroll, { offset, maxOffset in rootScrolled(tab, offset: offset, maxOffset: maxOffset) })
            .environment(\.rootBarHidden, isBarHidden))
    }

    private var isBarHidden: Bool { barScrolledAway && !voiceOver }

    /// `hideOnScroll`: content scrolled more than 8 down → hide; more than 8 back up (or the top, or a list too short to
    /// scroll) → show. Offsets are clamped, so the rubber-band bounce past the end never shows the bar.
    /// The anchor is the turning point: the shallowest offset while shown, the deepest while hidden.
    /// Frozen while a sheet / cover or the keyboard is up (the FAB menu and dialogs cover the list, so it cannot move).
    private func rootScrolled(_ tab: AppModel.Tab, offset: CGFloat, maxOffset: CGFloat) {
        let router = router(for: tab)
        guard tab == app.selectedTab, router.path.isEmpty else { return }
        let y = min(max(offset, 0), max(maxOffset, 0))
        guard router.sheet == nil, router.cover == nil, !keyboardShown else { scrollAnchor.y = y; return }
        if maxOffset <= 0 || y <= 0 {
            scrollAnchor.y = y
            setBar(hidden: false)
            return
        }
        let anchor = barScrolledAway ? max(scrollAnchor.y ?? y, y) : min(scrollAnchor.y ?? y, y)
        scrollAnchor.y = anchor
        if !barScrolledAway, y - anchor > 8 {
            scrollAnchor.y = y
            setBar(hidden: true)
        } else if barScrolledAway, anchor - y > 8 {
            scrollAnchor.y = y
            setBar(hidden: false)
        }
    }

    /// Tab switch, push / pop: the bar is always back.
    private func showBar() {
        scrollAnchor.y = nil
        setBar(hidden: false)
    }

    private func setBar(hidden: Bool) {
        guard hidden != barScrolledAway else { return }
        let easing = hidden ? Tokens.Motion.Easing.standardAccelerate : Tokens.Motion.Easing.emphasizedDecelerate
        let animation: Animation = reduceMotion
            ? Motion.fade(duration: Motion.short3)
            : .timingCurve(easing.x1, easing.y1, easing.x2, easing.y2, duration: hidden ? Motion.medium1 : Motion.medium2)
        withAnimation(animation) { barScrolledAway = hidden }
    }

    private func router(for tab: AppModel.Tab) -> Router {
        switch tab {
        case .home: app.homeRouter
        case .stats: app.statsRouter
        case .settings: app.settingsRouter
        }
    }

    private var tabSelection: Binding<Int> {
        Binding(
            get: { [.home, .stats, .settings].firstIndex(of: app.selectedTab) ?? 0 },
            set: { app.selectedTab = [AppModel.Tab.home, .stats, .settings][$0] }
        )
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

/// The navigation bar, hidden as soon as the selected tab pushes a screen (M3: root screens only).
private struct RootBar: View {
    @ObservedObject var router: Router
    @Binding var selection: Int
    let onRootChange: () -> Void

    var body: some View {
        if router.path.isEmpty {
            RootNavigationBar(items: [
                .init(id: 0, title: tr("nav_home"), icon: Icon.home, selectedIcon: Icon.homeFilled),
                .init(id: 1, title: tr("nav_stats"), icon: Icon.stats, selectedIcon: Icon.statsFilled),
                .init(id: 2, title: tr("nav_settings"), icon: Icon.settings, selectedIcon: Icon.settingsFilled),
            ], selection: $selection)
            .transition(.move(edge: .bottom))
            .onAppear(perform: onRootChange)  // back at the root (pop): the bar always comes back shown
        }
    }
}

private final class ScrollAnchor {
    var y: CGFloat?
}
