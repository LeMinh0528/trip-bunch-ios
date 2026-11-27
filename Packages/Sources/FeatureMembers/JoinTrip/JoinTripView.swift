import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-016 entry (modal "Tham gia trip"). Re-checks the request when the app returns to foreground.
struct JoinTripView: View {
    @StateObject private var viewModel: JoinTripViewModel
    let navigation: MembersNavigation
    @State private var snackbar: SnackbarMessage?
    @Environment(\.scenePhase) private var scenePhase

    init(viewModel: @autoclosure @escaping () -> JoinTripViewModel, navigation: MembersNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        JoinTripScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .onChange(of: scenePhase) { phase in if phase == .active { viewModel.send(.refresh) } }
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .snackbar(let text, let retry):
                        snackbar = SnackbarMessage(
                            text, style: .error, actionTitle: retry == nil ? nil : tr("action_retry"),
                            action: retry.map { intent in { @MainActor in viewModel.send(intent) } }
                        )
                    case .openTrip(let trip): navigation.openTrip(trip)
                    case .close: navigation.close()
                    case .goHome: navigation.goHome()
                    case .scan: navigation.openScan()
                    }
                }
            }
    }
}

/// Stateless SCR-016.
struct JoinTripScreen: View {
    let state: JoinTripUiState
    let onIntent: (JoinTripIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            if state.phase == .invalidLink {
                // wireframe: the "link no longer valid" message sits centred in the tray (`.empty`).
                phaseContent.frame(maxWidth: .infinity, maxHeight: .infinity).contentTray()
            } else {
                ScreenBody {
                    if let preview = state.preview { tripCard(preview) }
                    phaseContent
                }
                .refreshable { onIntent(.refresh) }
            }
            footer
        }
        .topBar(tr("join_title"))
        .closeButton { onIntent(.close) }
        // State-driven: the button (and the scrim) sends the intent; the ViewModel closes the dialog.
        .tripDialog(isPresented: Binding(get: { state.takenName != nil }, set: { _ in })) {
            TripDialog(
                kind: .warning, icon: Icon.warning, title: tr("join_error_placeholder_taken", ["name": state.takenName ?? ""]),
                message: tr("join_err_placeholder_taken_body"), primary: nil,
                cancel: .init(tr("action_ok")) { onIntent(.dismissTakenDialog) }
            )
        }
    }

    private func tripCard(_ preview: JoinPreview) -> some View {
        // Meta: calendar + dates, shield + the Owner's name (DESIGN "Dòng phụ có biểu tượng").
        var meta: [IconMetaLine.Item] = []
        if let dates = DateText.range(preview.startDate, preview.endDate) { meta.append(.init(icon: Icon.calendar, text: dates)) }
        meta.append(.init(icon: Icon.shield, text: preview.ownerName))
        return TripCard(icon: preview.icon, color: preview.color, title: preview.tripTitle, meta: [meta])
            .accessibilityHint(tr("join_owner_line", ["name": preview.ownerName]))
    }

    @ViewBuilder private var phaseContent: some View {
        switch state.phase {
        case .loading:
            LoadingState()
        case .choose:
            ChooseNameSection(
                placeholders: state.preview?.unclaimedPlaceholders ?? [], selected: state.selected, newName: state.newName,
                newNameError: state.newNameError, ownerName: state.ownerName,
                onSelect: { onIntent(.select($0)) }, onNewName: { onIntent(.newNameChanged($0)) }
            )
        case .pending(let request):
            PendingRequestSection(request: request, ownerName: state.ownerName)
        case .rejected(let request):
            let name = request.claimName ?? request.newDisplayName ?? request.requesterName
            EmptyState(
                illustration: Illustration(.requestDeclined), title: tr("join_rejected"),
                message: request.isRejectedAsTaken
                    ? tr("join_rejected_taken_body", ["name": name])
                    : tr("join_rejected_body", ["owner": state.ownerName, "name": name]),
                titleStyle: .titleLarge  // wireframe `.title`
            )
        case .invalidLink:
            EmptyState(
                illustration: Illustration(.linkExpired), title: tr("join_error_link_invalid"),
                message: tr("join_error_link_invalid_body")
            )
        case .loadError(let offline):
            ErrorState(
                title: tr("join_err_load_title"), message: offline ? tr("join_error_offline") : tr("err_load_server_body"),
                retryTitle: tr("join_retry"), illustration: offline ? .offline : .loadError
            ) { onIntent(.retry) }
        }
    }

    @ViewBuilder private var footer: some View {
        switch state.phase {
        case .choose:
            StickyFooter {
                if !state.isOnline { OfflineNote(tr("join_send_need_network")) }
                PrimaryButton(tr("join_cta"), isLoading: state.isSubmitting) { onIntent(.submit) }
                    .disabled(!state.canSend)
            }
        case .rejected:
            StickyFooter {
                PrimaryButton(tr("join_resend")) { onIntent(.resend) }
                GhostButton(tr("join_close")) { onIntent(.goHome) }
            }
        case .invalidLink:
            StickyFooter {
                PrimaryButton(tr("join_go_home")) { onIntent(.goHome) }
                GhostButton(tr("join_scan_another"), icon: Icon.scanQr) { onIntent(.scanAnother) }
            }
        case .pending:
            // "Huỷ yêu cầu" sits in the footer like the main button of other screens (DESIGN).
            StickyFooter {
                GhostButton(tr("join_cancel_request")) { onIntent(.cancelRequest) }.disabled(state.isSubmitting)
            }
        case .loading, .loadError:
            EmptyView()
        }
    }
}

#Preview("Choose") { NavigationStack { JoinTripScreen(state: JoinPreviewData.choose, onIntent: { _ in }) } }
#Preview("New name taken") { NavigationStack { JoinTripScreen(state: JoinPreviewData.newName, onIntent: { _ in }) } }
#Preview("Pending") { NavigationStack { JoinTripScreen(state: JoinPreviewData.pending, onIntent: { _ in }) } }
#Preview("Rejected") { NavigationStack { JoinTripScreen(state: JoinPreviewData.rejected, onIntent: { _ in }) } }
#Preview("Invalid link") { NavigationStack { JoinTripScreen(state: JoinPreviewData.invalid, onIntent: { _ in }) } }
#Preview("Offline") { NavigationStack { JoinTripScreen(state: JoinPreviewData.offline, onIntent: { _ in }) } }
#Preview("Loading") { NavigationStack { JoinTripScreen(state: JoinTripUiState(), onIntent: { _ in }) } }
