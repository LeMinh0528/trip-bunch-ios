import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-028 medium top app bar on the header band: actions row, hero (48pt thumb, Headline Small name,
/// dates · status, sync tag) and the primary tabs (badge on Thành viên).
struct TripBandHeader: View {
    let trip: Trip
    let state: TripDetailUiState
    let onIntent: (TripDetailIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    TopBarIconButton(Icon.back, accessibilityLabel: tr("action_back")) { onIntent(.back) }
                    Spacer()
                    FavoriteButton(isFavorite: trip.isFavorite) { onIntent(.toggleFavorite) }
                        .frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
                    if trip.isOwner {
                        IconButton(Icon.edit, accessibilityLabel: state.editDisabledReason ?? tr("trd_edit")) { onIntent(.editTapped) }
                            .opacity(state.editDisabledReason == nil ? 1 : 0.38)
                    }
                    OverflowMenuButton(accessibilityLabel: tr("trd_more_menu"), items: [
                        // Replaces the top-bar Share button (2026-11-25); archived: dimmed, tap says why (inv_archived).
                        OverflowMenuItem(icon: Icon.userAdd, title: tr("mem_invite"), isDisabled: !state.canShare,
                                         hasDividerBelow: true) { onIntent(.shareTapped) },
                        OverflowMenuItem(icon: Icon.history, title: tr("trd_menu_history")) { onIntent(.historyTapped) },
                        OverflowMenuItem(icon: Icon.settings, title: tr("trd_menu_settings")) { onIntent(.settingsTapped) },
                    ])
                }
                .frame(minHeight: ComponentSize.topAppBar)
                .padding(.horizontal, Spacing.xs)
                HStack(alignment: .top, spacing: Spacing.md) {
                    TripIconBadge(icon: trip.icon, color: trip.color, size: .hero)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(trip.title).typeStyle(.headlineSmall).foregroundStyle(AppColor.onSurface).lineLimit(2)
                            .accessibilityAddTraits(.isHeader)
                        Text(tr("common_dot_join", ["a": TripText.dates(trip), "b": TripText.status(trip)]))
                            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        SyncCountTag(count: state.syncCount, isPaused: state.isSyncPaused) { onIntent(.syncTapped) }
                    }
                }
                .padding(.leading, Spacing.lg)
                .padding(.trailing, Spacing.md)
                .padding(.bottom, Spacing.md)
            }
            // Misty ridges behind the actions and hero, bottom on the hero's bottom (mock 2026-11-29).
            .background(alignment: .bottomTrailing) { BandMistArt() }
            PrimaryTabs(
                TripTab.allCases.map(title),
                badges: [2: state.pendingJoinCount],
                selection: Binding(
                    get: { TripTab.allCases.firstIndex(of: state.selectedTab) ?? 0 },
                    set: { onIntent(.selectTab(TripTab.allCases[$0])) }
                )
            )
            .accessibilityHint(state.pendingJoinCount > 0
                ? tr("trd_tab_badge_a11y", ["tab": title(.members), "n": String(state.pendingJoinCount)]) : "")
        }
        .background(AppColor.headerBand.ignoresSafeArea(edges: .top))
    }

    private func title(_ tab: TripTab) -> String {
        switch tab {
        case .itinerary: tr("iti_tab_title")
        case .expenses: tr("trd_tab_expenses")
        case .members: tr("mem_title")
        }
    }
}
