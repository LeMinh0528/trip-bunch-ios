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
            case .prep: tabs.prep(viewModel.state.tripId)
            case .expenses: tabs.expenses(viewModel.state.tripId)
            case .members: tabs.members(viewModel.state.tripId)
            }
        }
        .snackbar($snackbar)
        .hidesNavigationBar()
        // SCR-019 slides up over the tabs, swipe down (or X / Back) closes it; the tab and its scroll stay as they were.
        .sheet(isPresented: Binding(get: { viewModel.state.isChatOpen }, set: { if !$0 { viewModel.send(.chatExit(.close)) } })) {
            tabs.chat(viewModel.state.tripId) { viewModel.send(.chatExit($0)) }.presentationDetents([.large])
        }
        .task { await viewModel.observeTrip() }
        .task { await viewModel.observeJoinRequests() }
        .task { await viewModel.observeSyncState() }
        .task { await viewModel.observeUnreadChat() }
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
        case .endFailed(let text):
            snackbar = SnackbarMessage(text, kind: .error, actionTitle: tr("action_retry")) { viewModel.send(.confirmEnd) }
        case .rule(let title, let message): snackbar = SnackbarMessage(message, kind: .rule, title: title, icon: Icon.sync)
        }
    }
}

struct TripDetailScreen<TabContent: View>: View {
    let state: TripDetailUiState
    let onIntent: (TripDetailIntent) -> Void
    @ViewBuilder let tabContent: (TripTab) -> TabContent
    /// Collapsing header (wireframe 04): the visible tab's scroll offset, the hero height, taps on the selected tab.
    @State private var scrollOffset: CGFloat = 0
    @State private var heroHeight: CGFloat = 0
    @State private var reselects = 0
    /// Height to clear for a snackbar shown by the tab body, so the chat button rises above it.
    @State private var tabSnackbarClearance: CGFloat = 0

    var body: some View {
        Group {
            if let trip = state.trip {
                VStack(spacing: 0) {
                    TripBandHeader(
                        trip: trip, state: state, onIntent: onIntent, offset: scrollOffset, heroHeight: heroHeight,
                        onHeroHeight: { heroHeight = $0 }, onReselect: { reselects += 1 }
                    )
                    // Banners open the content tray; the tab body (its own ScreenBody) continues it.
                    VStack(spacing: 0) {
                        TripDetailBanners(trip: trip, state: state, onIntent: onIntent)
                        tabContent(state.selectedTab)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .environment(\.tripPastEndPromptVisible, state.showsPastEndPrompt)
                            .environment(\.collapsingHeader, CollapsingHeader(
                                distance: heroHeight,
                                startsCollapsed: heroHeight > 0 && scrollOffset >= heroHeight,
                                scrollToTop: reselects,
                                onScroll: { scrollOffset = $0 }
                            ))
                            .nestedInContentTray()
                            .onPreferenceChange(SnackbarClearanceKey.self) { tabSnackbarClearance = $0 }
                            .overlay(alignment: .bottomLeading) {
                                if state.showsChatButton {
                                    ChatFab(hasUnread: state.hasUnreadChat, snackbarClearance: tabSnackbarClearance) {
                                        onIntent(.openChat)
                                    }
                                }
                            }
                    }
                    .contentTray()
                }
                .background(AppColor.headerBand.ignoresSafeArea())
                // Dialogs are state-driven: each button (and the scrim = Huỷ) sends its intent; the ViewModel closes it.
                .tripDialog(isPresented: Binding(get: { state.isCreatedDialogVisible }, set: { _ in })) {
                    TripDialog(
                        title: tr("trf_created_title"), message: tr("trf_created_body"),
                        primary: .init(tr("inv_share"), icon: Icon.share) { onIntent(.createdShareTapped) },
                        cancel: .init(tr("trf_created_later")) { onIntent(.dismissCreatedDialog) },
                        // Header art like the other dialogs (2026-12-24): boarding pass + tick, trail to a paper plane.
                        dismissesOnScrim: false, art: "dialog-created"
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
