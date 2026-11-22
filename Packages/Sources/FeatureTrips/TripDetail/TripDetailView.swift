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

    init(viewModel: @autoclosure @escaping () -> TripDetailViewModel, tabs: TripTabsContent, navigation: TripsNavigation) {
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
                    TripDetailBanners(trip: trip, state: state, onIntent: onIntent)
                    tabContent(state.selectedTab)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .background(AppColor.background)
                .overlay { if state.isCreatedDialogVisible { CreatedDialog(trip: trip, onIntent: onIntent) } }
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
                .alert(
                    tr("ext_end_confirm_title"),
                    isPresented: Binding(get: { state.isEndConfirmVisible }, set: { if !$0 { onIntent(.cancelEnd) } })
                ) {
                    Button(tr("ext_end_confirm")) { onIntent(.confirmEnd) }
                    Button(tr("action_cancel"), role: .cancel) { onIntent(.cancelEnd) }
                } message: {
                    Text(tr("ext_end_confirm_body"))
                }
            } else if let error = state.loadError {
                VStack(alignment: .leading, spacing: 0) {
                    TopBarIconButton(Icon.back, accessibilityLabel: tr("action_back")) { onIntent(.back) }
                        .padding(.horizontal, Spacing.sm)
                    ErrorState(title: tr("trd_err_load_title"), message: error) { onIntent(.retry) }
                    Spacer()
                }
                .background(AppColor.background)
            } else {
                LoadingState().frame(maxHeight: .infinity).background(AppColor.background)
            }
        }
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
