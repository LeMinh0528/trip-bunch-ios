import CoreModel
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-022 entry (pushed from the ⋯ menu of SCR-028).
struct TripSettingsView: View {
    @StateObject private var viewModel: TripSettingsViewModel
    let navigation: TripsNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> TripSettingsViewModel, navigation: TripsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        TripSettingsScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observeTrip() }
            .task { await viewModel.observeMembers() }
            .task { await viewModel.observeRates() }
            .task { await viewModel.observeSyncState() }
            .task { await viewModel.observeConnectivity() }
            .task {
                for await effect in viewModel.effects.stream() {
                    let id = viewModel.state.tripId
                    switch effect {
                    case .editTrip: navigation.openEditTrip(id)
                    case .back: navigation.close()
                    case .removed: navigation.tripRemoved()
                    case .myBalance(let member): navigation.openMyBalance(id, member)
                    case .error(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

struct TripSettingsScreen: View {
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        content
            .topBar(tr("tse_title"))
            .toolbar {
                if state.isOwner {
                    ToolbarItem(placement: .primaryAction) {
                        SmallButton(tr("tse_edit_trip"), icon: Icon.edit) { onIntent(.editTapped) }
                            .disabled(state.trip?.lockState.isReadOnly ?? true)
                    }
                }
            }
            .sheet(item: Binding(get: { state.sheet }, set: { if $0 == nil { onIntent(.dismissSheet) } })) { sheet in
                sheetContent(sheet)
            }
            .alert(
                confirmTitle,
                isPresented: Binding(get: { state.confirm != nil }, set: { if !$0 { onIntent(.cancelConfirm) } })
            ) {
                Button(confirmButton) { onIntent(.confirm) }
                Button(tr("action_cancel"), role: .cancel) { onIntent(.cancelConfirm) }
            } message: {
                Text(confirmMessage)
            }
            .alert(
                state.explain?.title ?? "",
                isPresented: Binding(get: { state.explain != nil }, set: { if !$0 { onIntent(.dismissExplain) } })
            ) {
                if state.explain?.showsBalanceAction == true {
                    Button(tr("tse_view_my_balance")) { onIntent(.viewMyBalance) }
                }
                Button(tr("action_ok"), role: .cancel) { onIntent(.dismissExplain) }
            } message: {
                Text(state.explain?.message ?? "")
            }
    }

    @ViewBuilder private var content: some View {
        if let trip = state.trip {
            ScreenBody {
                if !state.isOnline { OfflineNote(tr("tse_need_network")) }
                TripInfoSection(trip: trip)
                TripLifecycleSection(state: state, onIntent: onIntent)
                FxRatesSection(trip: trip, state: state, onIntent: onIntent)
                TripAdminSection(trip: trip, state: state, onIntent: onIntent)
            }
        } else if state.isLoading {
            LoadingState().frame(maxHeight: .infinity).background(AppColor.background)
        } else {
            ErrorState(title: tr("trf_err_not_found_title"), message: tr("trf_err_not_found_body"), retryTitle: tr("action_back")) {
                onIntent(.back)
            }
            .frame(maxHeight: .infinity)
            .background(AppColor.background)
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: TripSettingsSheet) -> some View {
        switch sheet {
        case .fxRate(let code):
            FxRateSheet(
                currency: code, base: state.trip?.baseCurrency ?? .vnd,
                initialText: state.rates.first { $0.currency == code }?.rateToBase.description ?? "",
                error: state.fxError, isSubmitting: state.isSubmitting, isOnline: state.isOnline,
                onSave: { onIntent(.saveRate($0, $1)) }, onClose: { onIntent(.dismissSheet) }
            )
            .fullHeightSheet()
        case .transferOwner:
            TransferOwnerSheet(candidates: state.transferCandidates, onPick: { onIntent(.transferPicked($0)) }) {
                onIntent(.dismissSheet)
            }
            .shortSheet()
        case .delete:
            DeleteTripSheet(state: state, onIntent: onIntent).fullHeightSheet()
        }
    }

    private var confirmTitle: String {
        switch state.confirm {
        case .transition(.start): tr("tse_start_confirm_title")
        case .transition(.end): tr("ext_end_confirm_title")
        case .transition(.reopen): tr("tse_reopen_confirm_title")
        case .archive: tr("tse_archive_confirm_title")
        case .unarchive: tr("tse_unarchive")
        case .leave: tr("tse_leave_confirm_title", ["trip": state.trip?.title ?? ""])
        case .transfer(let member): tr("tse_transfer_confirm_title", ["name": member.displayName])
        case nil: ""
        }
    }

    private var confirmMessage: String {
        switch state.confirm {
        case .transition(.end):
            state.pendingExpenseCount > 0
                ? tr("tse_end_pending_warning", ["n": String(state.pendingExpenseCount)])
                : tr("ext_end_confirm_body")
        case .transition(.reopen): tr("tse_reopen_confirm_body")
        // TODO(domain): show tse_archive_balance_warning only when a balance ≠ 0 (needs SettlementDomain balances).
        case .archive: tr("tse_archive_balance_warning")
        case .leave: tr("tse_leave_confirm_body")
        default: ""
        }
    }

    private var confirmButton: String {
        switch state.confirm {
        case .transition(.start): tr("tse_start")
        case .transition(.end): tr("ext_end_confirm")
        case .transition(.reopen): tr("tse_reopen")
        case .archive: tr("tse_archive")
        case .unarchive: tr("tse_unarchive")
        case .leave: tr("tse_leave")
        case .transfer: tr("tse_transfer_owner")
        case nil: tr("action_ok")
        }
    }
}

#Preview("Owner") {
    NavigationStack { TripSettingsScreen(state: TripSettingsPreviewData.owner, onIntent: { _ in }) }
}

#Preview("Participant") {
    NavigationStack { TripSettingsScreen(state: TripSettingsPreviewData.participant, onIntent: { _ in }) }
}

#Preview("Archived") {
    NavigationStack { TripSettingsScreen(state: TripSettingsPreviewData.archived, onIntent: { _ in }) }
}

#Preview("Offline") {
    NavigationStack { TripSettingsScreen(state: TripSettingsPreviewData.offline, onIntent: { _ in }) }
}

#Preview("Loading") {
    NavigationStack { TripSettingsScreen(state: TripSettingsUiState(tripId: PreviewSamples.dalat.id), onIntent: { _ in }) }
}
