import CoreModel
import DesignSystem
import SwiftUI
import Sync

/// SCR-025 entry.
struct SyncStatusView: View {
    @StateObject private var viewModel: SyncStatusViewModel
    private let navigation: SyncNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> SyncStatusViewModel, navigation: SyncNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        SyncStatusScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .edit(let item): navigation.editItem(item)
                    case .error(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

struct SyncStatusScreen: View {
    let state: SyncStatusUiState
    let onIntent: (SyncStatusIntent) -> Void

    var body: some View {
        content
            .topBar(tr("syn_title"), subtitle: state.isOnline ? nil : tr("common_offline"))
            .tripDialog(isPresented: Binding(get: { state.pendingDiscard != nil }, set: { _ in })) {
                TripDialog(
                    kind: .danger, icon: Icon.delete, title: tr("syn_discard_confirm_title"), message: tr("syn_discard_confirm_body"),
                    primary: .init(tr("syn_discard"), isDestructive: true) { onIntent(.discardConfirmed) },
                    cancel: .init(tr("action_cancel")) { onIntent(.discardCancelled) }
                )
            }
    }

    @ViewBuilder private var content: some View {
        if state.isLoading {
            LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
        } else if state.blocks.isEmpty {
            EmptyState(illustration: Illustration(.emptyArchive), title: tr("syn_empty"))
                .frame(maxHeight: .infinity, alignment: .top)
                .contentTray()
        } else {
            ScrollViewReader { proxy in
                ScreenBody {
                    if !state.isOnline { OfflineNote(tr("syn_discard_need_network")) }
                    ForEach(state.blocks) { block in
                        TripSyncBlock(
                            block: block, isOnline: state.isOnline, discardingId: state.discardingId, onIntent: onIntent,
                            onBannerTap: { id in withAnimation { proxy.scrollTo(id, anchor: .center) } }
                        )
                        .id(block.id)
                    }
                }
                .onAppear {
                    if let focus = state.focusTrip { proxy.scrollTo(focus, anchor: .top) }
                }
            }
        }
    }
}

#Preview("Content") { NavigationStack { SyncStatusScreen(state: SyncPreviewData.content, onIntent: { _ in }) } }
#Preview("Offline") { NavigationStack { SyncStatusScreen(state: SyncPreviewData.offline, onIntent: { _ in }) } }
#Preview("Empty") { NavigationStack { SyncStatusScreen(state: SyncPreviewData.empty, onIntent: { _ in }) } }
#Preview("Loading") { NavigationStack { SyncStatusScreen(state: SyncPreviewData.loading, onIntent: { _ in }) } }
