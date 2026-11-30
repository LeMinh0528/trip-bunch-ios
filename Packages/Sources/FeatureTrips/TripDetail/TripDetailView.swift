import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-028 entry: band header + tab strip, hosting the injected tab bodies.
struct TripDetailView: View {
    @StateObject private var viewModel: TripDetailViewModel
    let tabs: TripTabsContent
    let navigation: TripsNavigation
    @State private var snackbar: SnackbarMessage?

    init(
        viewModel: @autoclosure @escaping () -> TripDetailViewModel, tabs: TripTabsContent,
        navigation: TripsNavigation
    ) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.tabs = tabs
        self.navigation = navigation
    }

    var body: some View {
        TripDetailScreen(state: viewModel.state, onIntent: viewModel.send) { tab in
            switch tab {
            case .itinerary: tabs.itinerary(viewModel.state.tripId)
            case .expenses: tabs.expenses(viewModel.state.tripId)
            case .members: tabs.members(viewModel.state.tripId)
            }
        }
        .snackbar($snackbar)
        .hidesNavigationBar()
        .task { await viewModel.observeTrip() }
        .task { await viewModel.observeJoinRequests() }
        .task { await viewModel.observeSyncState() }
        .task { await viewModel.observeConnectivity() }
        .task {
            for await effect in viewModel.effects.stream() { handle(effect) }
        }
    }

    private func handle(_ effect: TripDetailUiEffect) {
        let id = viewModel.state.tripId
        switch effect {
        case .navigate(.back): navigation.close()
        case .navigate(.edit): navigation.openEditTrip(id)
        case .navigate(.history): navigation.openHistory(id)
        case .navigate(.settings): navigation.openTripSettings(id)
        case .navigate(.syncStatus): navigation.openSyncStatus(id)
        case .navigate(.removed): navigation.tripRemoved()
        case .message(let text, let isError): snackbar = SnackbarMessage(text, style: isError ? .error : .info)
        case .rule(let title, let message): snackbar = SnackbarMessage(message, kind: .rule, title: title, icon: Icon.sync)
        }
    }
}

struct TripDetailScreen<TabContent: View>: View {
    let state: TripDetailUiState
    let onIntent: (TripDetailIntent) -> Void
    @ViewBuilder let tabContent: (TripTab) -> TabContent

    var body: some View {
        Group {
            if let trip = state.trip {
                VStack(spacing: 0) {
                    TripBandHeader(trip: trip, state: state, onIntent: onIntent)
                    // Banners open the content tray; the tab body (its own ScreenBody) continues it.
                    VStack(spacing: 0) {
                        TripDetailBanners(trip: trip, state: state, onIntent: onIntent)
                        tabContent(state.selectedTab)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .environment(\.tripPastEndPromptVisible, state.showsPastEndPrompt)
                            .nestedInContentTray()
                    }
                    // Contour pattern behind every tab; the tab bodies leave the tray ground transparent.
                    .background(alignment: .bottomTrailing) { TrayTopoPattern() }
                    .contentTray()
                }
                .background(AppColor.headerBand.ignoresSafeArea())
                // Dialogs are state-driven: each button (and the scrim = Huỷ) sends its intent; the ViewModel closes it.
                .tripDialog(isPresented: Binding(get: { state.isCreatedDialogVisible }, set: { _ in })) {
                    TripDialog(
                        kind: .success, icon: trip.icon.symbol, title: tr("trf_created_title"), message: tr("trf_created_body"),
                        primary: .init(tr("inv_share"), icon: Icon.share) { onIntent(.createdShareTapped) },
                        cancel: .init(tr("trf_created_later")) { onIntent(.dismissCreatedDialog) },
                        dismissesOnScrim: false
                    )
                }
                .sheet(isPresented: Binding(get: { state.isInviteVisible }, set: { if !$0 { onIntent(.closeInvite) } })) {
                    InviteSheet(
                        tripTitle: trip.title, joinURL: trip.joinURL, isArchived: trip.isArchived,
                        onShowQr: { onIntent(.showQr) }, onCopied: { onIntent(.linkCopied) }
                    )
                    .shortSheet()
                }
                .fullScreenCover(isPresented: Binding(get: { state.isQrVisible }, set: { if !$0 { onIntent(.closeQr) } })) {
                    if let url = trip.joinURL {
                        QrCodeScreen(url: url, tripTitle: trip.title, icon: trip.icon, color: trip.color,
                                     dates: TripText.dates(trip)) { onIntent(.closeQr) }
                    }
                }
                .tripDialog(isPresented: Binding(get: { state.isEndConfirmVisible }, set: { _ in })) {
                    TripDialog(
                        kind: .brand, icon: Icon.flag, title: tr("ext_end_confirm_title"), message: endConfirmMessage,
                        primary: .init(tr("ext_end_confirm")) { onIntent(.confirmEnd) },
                        cancel: .init(tr("action_cancel")) { onIntent(.cancelEnd) }
                    )
                }
            } else if let error = state.loadError {
                VStack(alignment: .leading, spacing: 0) {
                    TopBarIconButton(Icon.back, accessibilityLabel: tr("action_back")) { onIntent(.back) }
                        .padding(.horizontal, Spacing.xs)
                        .frame(minHeight: ComponentSize.topAppBar)
                    // wireframe E7: the message is centred in the tray.
                    ErrorState(title: tr("trd_err_load_title"), message: error) { onIntent(.retry) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentTray()
                }
                .background(AppColor.headerBand.ignoresSafeArea())
            } else {
                LoadingState().frame(maxHeight: .infinity).contentTray()
            }
        }
    }

    /// Unsynced expenses would be left out of the settlement: say so inside the confirmation.
    private var endConfirmMessage: String {
        guard state.syncCount > 0 else { return tr("ext_end_confirm_body") }
        return tr("ext_end_confirm_body") + "\n\n" + tr("ext_end_confirm_unsynced", ["n": String(state.syncCount)])
    }
}

#Preview("Owner · ongoing") {
    TripDetailScreen(state: TripDetailPreviewData.owner, onIntent: { _ in }) { _ in TripDetailPreviewData.tabPlaceholder }
}

#Preview("Owner · past end, sync paused") {
    TripDetailScreen(state: TripDetailPreviewData.pastEnd, onIntent: { _ in }) { _ in TripDetailPreviewData.tabPlaceholder }
}

#Preview("Participant · archived") {
    TripDetailScreen(state: TripDetailPreviewData.archived, onIntent: { _ in }) { _ in TripDetailPreviewData.tabPlaceholder }
}

#Preview("Created dialog") {
    TripDetailScreen(state: TripDetailPreviewData.created, onIntent: { _ in }) { _ in TripDetailPreviewData.tabPlaceholder }
}

#Preview("Error") {
    TripDetailScreen(state: TripDetailPreviewData.error, onIntent: { _ in }) { _ in TripDetailPreviewData.tabPlaceholder }
}

#Preview("Loading") {
    TripDetailScreen(state: TripDetailPreviewData.loading, onIntent: { _ in }) { _ in TripDetailPreviewData.tabPlaceholder }
}

#Preview("End confirm") {
    TripDetailScreen(state: previewVariant(TripDetailPreviewData.pastEnd) { $0.isEndConfirmVisible = true }, onIntent: { _ in }) { _ in
        TripDetailPreviewData.tabPlaceholder
    }
}

#Preview("Invite sheet") {
    TripDetailScreen(state: previewVariant(TripDetailPreviewData.owner) { $0.isInviteVisible = true }, onIntent: { _ in }) { _ in
        TripDetailPreviewData.tabPlaceholder
    }
}
