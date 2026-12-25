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
            .task { await viewModel.observeBalances() }
            .task {
                for await effect in viewModel.effects.stream() {
                    let id = viewModel.state.tripId
                    switch effect {
                    case .editTrip: navigation.openEditTrip(id)
                    case .back: navigation.close()
                    case .removed: navigation.tripRemoved()
                    case .myBalance(let member): navigation.openMyBalance(id, member)
                    case .error(let text): snackbar = SnackbarMessage(text, style: .error)
                    case .explain(let explain):
                        snackbar = TripSettingsScreen.ruleSnackbar(explain) {
                            viewModel.send(explain.showsUnarchiveAction ? .unarchiveTapped : .viewMyBalance)
                        }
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
            .topBar(tr("trd_menu_settings"))
            .toolbar {
                if state.isOwner {
                    ToolbarItem(placement: .primaryAction) {
                        SmallButton(tr("tse_edit_trip"), icon: Icon.edit) { onIntent(.editTapped) }
                            .disabled(!state.canEditTrip)
                    }
                }
            }
            .sheet(item: Binding(get: { state.sheet }, set: { if $0 == nil { onIntent(.dismissSheet) } })) { sheet in
                sheetContent(sheet)
            }
            // Dialogs are state-driven: each button (and the scrim = Huỷ) sends its intent; the ViewModel closes it.
            .tripDialog(isPresented: Binding(get: { state.confirm != nil }, set: { _ in })) {
                TripDialog(
                    kind: confirmKind, icon: confirmIcon, title: confirmTitle, message: confirmMessage.isEmpty ? nil : confirmMessage,
                    primary: .init(confirmButton, isDestructive: confirmKind == .danger) { onIntent(.confirm) },
                    cancel: .init(tr("action_cancel")) { onIntent(.cancelConfirm) },
                    // Archive / unarchive: suitcase-of-photos header art instead of the small box tile (2026-12-24).
                    art: state.confirm == .archive || state.confirm == .unarchive ? "dialog-archive" : nil
                )
            } accessory: {
                // Archive: amber warnings inside the dialog, balance only while a balance ≠ 0, chat only when on.
                if state.confirm == .archive {
                    VStack(spacing: Spacing.sm) {
                        if state.hasOpenBalance { Banner(tr("tse_archive_balance_warning"), style: .warning) }
                        if state.trip?.chatEnabled == true { Banner(tr("tse_archive_chat_warning"), style: .warning) }
                    }
                }
            }
    }

    /// E4 rule snackbar: the refusal and, for a balance, "Xem số dư của bạn" / for an archived trip, "Bỏ lưu trữ".
    static func ruleSnackbar(_ explain: TripSettingsExplain, onAction: @escaping @MainActor () -> Void) -> SnackbarMessage {
        let actionTitle = explain.showsBalanceAction ? tr("tse_view_my_balance")
            : explain.showsUnarchiveAction ? tr("tse_unarchive") : nil
        return SnackbarMessage(
            explain.message, kind: .rule, title: explain.title,
            icon: explain.showsBalanceAction ? Icon.scale : explain.tripChanged ? Icon.sync : nil,
            actionTitle: actionTitle, action: actionTitle == nil ? nil : onAction
        )
    }

    @ViewBuilder private var content: some View {
        if let trip = state.trip {
            ScreenBody {
                if !state.isOnline { OfflineNote(tr("tse_need_network")) }
                TripInfoSection(trip: trip)
                TripLifecycleSection(state: state, onIntent: onIntent)
                FxRatesSection(trip: trip, state: state, onIntent: onIntent)
                ChatSection(state: state, onIntent: onIntent)
                TripAdminSection(trip: trip, state: state, onIntent: onIntent)
            }
        } else if state.isLoading {
            LoadingState().frame(maxHeight: .infinity).contentTray()
        } else {
            ErrorState(title: tr("trf_err_not_found_title"), message: tr("trf_err_not_found_body"), retryTitle: tr("action_back")) {
                onIntent(.back)
            }
            .frame(maxHeight: .infinity)
            .contentTray()
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: TripSettingsSheet) -> some View {
        switch sheet {
        case .fxRate(let code):
            FxRateSheet(
                currency: code, base: state.trip?.baseCurrency ?? .vnd, frequent: state.frequentCurrencies,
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

    private var confirmKind: TripDialog.Kind {
        switch state.confirm {
        case .leave: .danger
        case .transition(.end), .archive, .transfer: .warning
        default: .brand
        }
    }

    private var confirmIcon: String {
        switch state.confirm {
        case .transition(.start): Icon.play
        case .transition(.end): Icon.flag
        case .transition(.reopen): Icon.retry
        case .archive, .unarchive: Icon.archive
        case .leave: Icon.logout
        case .transfer: Icon.userSettings
        case nil: Icon.info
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
                ? tr("ext_end_confirm_body") + "\n\n" + tr("ext_end_confirm_unsynced", ["n": String(state.pendingExpenseCount)])
                : tr("ext_end_confirm_body")
        case .transition(.reopen): tr("tse_reopen_confirm_body")
        case .archive: tr("tse_archive_confirm_body")
        case .leave: tr("tse_leave_confirm_body")
        default: ""
        }
    }

    private var confirmButton: String {
        switch state.confirm {
        case .transition(.start): tr("tse_start")
        case .transition(.end): tr("ext_end_confirm")
        case .transition(.reopen): tr("tse_reopen")
        case .archive: tr("tse_archive_confirm")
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

#Preview("Status changed (E4)") {
    NavigationStack {
        TripSettingsScreen(state: TripSettingsPreviewData.owner, onIntent: { _ in })
            .snackbar(.constant(TripSettingsScreen.ruleSnackbar(TripSettingsExplain(
                title: "Chuyến đi vừa được cập nhật",
                message: "Chuyến đi vừa được thay đổi ở nơi khác. Đã tải lại trạng thái mới nhất.", tripChanged: true
            )) {}))
    }
}
