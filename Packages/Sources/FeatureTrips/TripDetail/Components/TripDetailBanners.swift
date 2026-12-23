import DesignSystem
import SwiftUI
import TripDomain
import UIKit

/// Cards between the tab strip and the tab body: archived notice, Owner past-end prompt, sync paused (E5).
struct TripDetailBanners: View {
    let trip: Trip
    let state: TripDetailUiState
    let onIntent: (TripDetailIntent) -> Void

    var body: some View {
        let visible = trip.isArchived || state.showsPastEndPrompt || state.pausedItemsText != nil
        if visible {
            VStack(spacing: Spacing.sm) {
                if trip.isArchived {
                    PromptCard(icon: Icon.archive, title: tr("trd_archived_banner"))
                }
                if state.showsPastEndPrompt {
                    PromptCard(icon: Icon.flag, title: tr("trd_past_end_title"), message: tr("trd_past_end_body"), isWarning: true) {
                        ButtonRow {
                            GhostButton(tr("trf_created_later")) { onIntent(.dismissPastEnd) }
                        } primary: {
                            PrimaryButton(tr("ext_end_trip"), isLoading: state.isEnding) { onIntent(.endTripTapped) }
                                .disabled(!state.isOnline)
                        }
                        if !state.isOnline { OfflineNote(tr("ext_end_need_network")) }
                    }
                }
                if let items = state.pausedItemsText {
                    Banner(
                        tr("trd_sync_paused_banner", ["items": items]), style: .danger,
                        actionTitle: tr("trd_sync_paused_action")
                    ) { onIntent(.syncTapped) }
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.lg)
        }
    }
}

/// SCR-028 §7 chat button: small round FAB, no badge, above the tab's primary FAB (the Members tab has none); hidden
/// while the keyboard is up.
/// SCR-028 chat button (wireframe 14, 2026-12-13): round 56, white with a hairline, bottom-left (opposite the tab's
/// primary FAB); red dot while the trip chat has messages newer than the last time it was opened.
struct ChatFab: View {
    var hasUnread = false
    /// A snackbar of the tab under it (preference); the trip screen's own bar comes through the environment.
    var snackbarClearance: CGFloat = 0
    let action: () -> Void
    @State private var isKeyboardVisible = false
    @Environment(\.snackbarClearance) private var screenSnackbarClearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Image(systemName: Icon.chat)
                .font(.system(size: ComponentSize.icon, weight: .medium))
                .frame(width: ComponentSize.fab, height: ComponentSize.fab)
                .foregroundStyle(AppColor.primary)
                .background(AppColor.card, in: Circle())
                .overlay(Circle().strokeBorder(AppColor.outlineVariant, lineWidth: 1))
                .overlay(alignment: .topTrailing) {
                    if hasUnread {
                        Circle().fill(AppColor.error).frame(width: 10, height: 10)
                            .overlay(Circle().stroke(AppColor.card, lineWidth: 2))
                            .padding(13)
                    }
                }
                .fabShadow()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr(hasUnread ? "cht_fab_unread" : "cht_fab"))
        .padding(.leading, Spacing.lg)
        .padding(.bottom, Spacing.lg + max(snackbarClearance, screenSnackbarClearance))
        .animation(Motion.enter(reduceMotion: reduceMotion), value: max(snackbarClearance, screenSnackbarClearance))
        .opacity(isKeyboardVisible ? 0 : 1)
        .allowsHitTesting(!isKeyboardVisible)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in isKeyboardVisible = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in isKeyboardVisible = false }
    }
}
