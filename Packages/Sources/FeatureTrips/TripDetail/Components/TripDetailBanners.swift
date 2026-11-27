import DesignSystem
import SwiftUI
import TripDomain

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
