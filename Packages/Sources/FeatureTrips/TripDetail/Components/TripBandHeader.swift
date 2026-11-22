import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-028 band: actions row, hero (icon, title, dates · status, sync tag) and the tab strip.
struct TripBandHeader: View {
    let trip: Trip
    let state: TripDetailUiState
    let onIntent: (TripDetailIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: 0) {
                BandIconButton(Icon.back, accessibilityLabel: tr("action_back")) { onIntent(.back) }
                Spacer()
                FavoriteButton(isFavorite: trip.isFavorite, tint: AppColor.onPrimary) { onIntent(.toggleFavorite) }
                BandIconButton(Icon.share, accessibilityLabel: tr("inv_share")) { onIntent(.shareTapped) }
                    .opacity(state.canShare ? 1 : 0.4)
                if trip.isOwner {
                    BandIconButton(Icon.edit, accessibilityLabel: state.editDisabledReason ?? tr("trd_edit")) { onIntent(.editTapped) }
                        .opacity(state.editDisabledReason == nil ? 1 : 0.4)
                }
                Menu {
                    Button { onIntent(.historyTapped) } label: { Label(tr("trd_menu_history"), systemImage: Icon.history) }
                    Button { onIntent(.settingsTapped) } label: { Label(tr("trd_menu_settings"), systemImage: Icon.settings) }
                } label: {
                    Image(systemName: Icon.more)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(AppColor.onPrimary)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: Radius.icon))
                        .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                }
                .accessibilityLabel(tr("trd_more_menu"))
            }
            HStack(alignment: .top, spacing: Spacing.md) {
                TripIconBadge(icon: trip.icon, color: trip.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(trip.title).typeStyle(.titleHero).foregroundStyle(AppColor.onPrimary).lineLimit(2)
                        .accessibilityAddTraits(.isHeader)
                    Text(tr("common_dot_join", ["a": TripText.dates(trip), "b": TripText.status(trip)]))
                        .typeStyle(.caption).foregroundStyle(AppColor.onPrimaryMuted)
                    SyncCountTag(count: state.syncCount, isPaused: state.isSyncPaused) { onIntent(.syncTapped) }
                }
            }
            .padding(.horizontal, Spacing.sm)
            TripTabStrip(selected: state.selectedTab, pendingJoinCount: state.pendingJoinCount) { onIntent(.selectTab($0)) }
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.top, Spacing.xs)
        .background(AppColor.primary.ignoresSafeArea(edges: .top))
    }
}

/// Lịch trình · Chi phí · Thành viên inside the band; active tab white with a 3pt underline.
private struct TripTabStrip: View {
    let selected: TripTab
    let pendingJoinCount: Int
    let onSelect: (TripTab) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(TripTab.allCases, id: \.self) { tab in
                let isOn = tab == selected
                Button { onSelect(tab) } label: {
                    VStack(spacing: 6) {
                        HStack(spacing: Spacing.xs) {
                            Text(title(tab)).typeStyle(isOn ? .bodyStrong : .body)
                            if tab == .members && pendingJoinCount > 0 { CountBadge(pendingJoinCount, isOnBand: true) }
                        }
                        .foregroundStyle(isOn ? AppColor.onPrimary : AppColor.onPrimaryMuted)
                        Rectangle().fill(isOn ? AppColor.onPrimary : Color.clear).frame(height: 3)
                    }
                    .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityTitle(tab))
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: selected)
    }

    private func title(_ tab: TripTab) -> String {
        switch tab {
        case .itinerary: tr("iti_tab_title")
        case .expenses: tr("trd_tab_expenses")
        case .members: tr("mem_title")
        }
    }

    private func accessibilityTitle(_ tab: TripTab) -> String {
        guard tab == .members, pendingJoinCount > 0 else { return title(tab) }
        return tr("trd_tab_badge_a11y", ["tab": title(tab), "n": String(pendingJoinCount)])
    }
}
