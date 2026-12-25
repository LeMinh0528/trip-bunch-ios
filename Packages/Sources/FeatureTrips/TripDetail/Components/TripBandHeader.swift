import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-028 medium top app bar on the flat header band: actions row, hero (48pt thumb, 24/30 700 name, dates + trip
/// status chip, sync tag) and the primary tabs (badge on Thành viên).
/// Collapsing (wireframe 04 "Cuộn: thanh trên thu gọn"): the tab's scroll [offset] slides the hero away under the actions
/// row, where the name then fades in; the tabs stay pinned below.
struct TripBandHeader: View {
    let trip: Trip
    let state: TripDetailUiState
    let onIntent: (TripDetailIntent) -> Void
    var offset: CGFloat = 0
    /// Natural hero height (0 = not measured yet); reported through [onHeroHeight].
    var heroHeight: CGFloat = 0
    var onHeroHeight: (CGFloat) -> Void = { _ in }
    /// Tap on the tab that is already selected: back to the top.
    var onReselect: () -> Void = {}

    private var collapsed: CGFloat { min(max(offset, 0), heroHeight) }
    private var fraction: CGFloat { heroHeight > 0 ? collapsed / heroHeight : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    TopBarIconButton(Icon.back, accessibilityLabel: tr("action_back")) { onIntent(.back) }
                    // Collapsed: the name moves up here, fading in once the big one has slid under this row.
                    let q = min(max((fraction - 0.6) / 0.4, 0), 1)
                    Text(trip.title).typeStyle(.titleCard).foregroundStyle(AppColor.onSurface).lineLimit(1)
                        .padding(.horizontal, Spacing.xs)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .opacity(q)
                        .offset(y: (1 - q) * 6)
                        .accessibilityHidden(true)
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
                        // Dates then the status chip on one line; stacked when they do not fit (large text).
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 6) { datesText; TripText.statusChip(trip) }
                            VStack(alignment: .leading, spacing: Spacing.xs) { datesText; TripText.statusChip(trip) }
                        }
                        .accessibilityElement(children: .combine)
                        SyncCountTag(count: state.syncCount, isPaused: state.isSyncPaused) { onIntent(.syncTapped) }
                    }
                }
                .padding(.leading, Spacing.lg)
                .padding(.trailing, Spacing.md)
                .padding(.bottom, Spacing.md)
                .fixedSize(horizontal: false, vertical: true)
                .background {
                    GeometryReader { hero in
                        Color.clear
                            .onAppear { onHeroHeight(hero.size.height) }
                            .onChange(of: hero.size.height) { onHeroHeight($0) }
                    }
                }
                .opacity(1 - min(fraction / 0.8, 1))
                // Shrinks from the top: the hero slides up under the actions row.
                .frame(height: heroHeight > 0 ? heroHeight - collapsed : nil, alignment: .bottom)
                .clipped()
            }
            PrimaryTabs(
                TripTab.allCases.map(title),
                badges: [TripTab.allCases.firstIndex(of: .members) ?? 0: state.pendingJoinCount],
                selection: Binding(
                    get: { TripTab.allCases.firstIndex(of: state.selectedTab) ?? 0 },
                    set: {
                        let tab = TripTab.allCases[$0]
                        if tab == state.selectedTab { onReselect() } else { onIntent(.selectTab(tab)) }
                    }
                )
            )
            .accessibilityHint(state.pendingJoinCount > 0
                ? tr("trd_tab_badge_a11y", ["tab": title(.members), "n": String(state.pendingJoinCount)]) : "")
        }
        .background(AppColor.headerBand.ignoresSafeArea(edges: .top))
    }

    private var datesText: some View {
        Text(TripText.dates(trip)).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
    }

    private func title(_ tab: TripTab) -> String {
        switch tab {
        case .itinerary: tr("iti_tab_title")
        case .prep: tr("prp_tab")
        case .expenses: tr("trd_tab_expenses")
        case .members: tr("mem_title")
        }
    }
}
