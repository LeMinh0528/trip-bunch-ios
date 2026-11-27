import CoreModel
import DesignSystem
import ExpenseDomain
import SwiftUI

/// SCR-012 entry.
struct ExpenseDetailView: View {
    @StateObject private var viewModel: ExpenseDetailViewModel
    private let navigation: ExpenseNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> ExpenseDetailViewModel, navigation: ExpenseNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        ExpenseDetailScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openForm: navigation.openForm(viewModel.tripId, viewModel.expenseId, nil)
                    case .openSyncStatus: navigation.openSyncStatus(viewModel.tripId)
                    case .close: navigation.close()
                    case .snackbar(let text, let isError): snackbar = SnackbarMessage(text, style: isError ? .error : .info)
                    }
                }
            }
    }
}

struct ExpenseDetailScreen: View {
    let state: ExpenseDetailUiState
    let onIntent: (ExpenseDetailIntent) -> Void

    var body: some View {
        Group {
            switch state.phase {
            case .loading: LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
            case .deleted:
                EmptyState(illustration: Illustration(.loadError), title: tr("exd_err_deleted"),
                           message: tr("exd_err_deleted_body")) {
                    PrimaryButton(tr("action_back")) { onIntent(.back) }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .contentTray()
            case .content:
                if let expense = state.expense, let trip = state.trip {
                    ScreenBody {
                        DetailHeader(expense: expense, trip: trip) { onIntent(.openSyncStatus) }
                        DetailPeople(expense: expense, members: state.members)
                        DetailFooterInfo(expense: expense, members: state.members)
                        RevisionsBlock(revisions: state.revisions, timeZone: trip.timeZone) { onIntent(.retryRevisions) }
                    }
                }
            }
        }
        .topBar(state.expense?.title ?? "")
        .toolbar {
            if state.canEdit && state.phase == .content {
                ToolbarItemGroup(placement: .primaryAction) {
                    TopBarIconButton(Icon.edit, accessibilityLabel: tr("exd_edit")) { onIntent(.edit) }
                    OverflowMenuButton(items: [
                        OverflowMenuItem(icon: Icon.delete, title: tr("exd_delete"), isDestructive: true) { onIntent(.deleteTapped) },
                    ])
                }
            }
        }
        .tripDialog(isPresented: Binding(get: { state.showDeleteConfirm }, set: { _ in })) {
            TripDialog(
                kind: .danger, icon: Icon.delete, title: tr("exd_delete_confirm"),
                primary: .init(tr("action_delete"), isDestructive: true) { onIntent(.deleteConfirmed) },
                cancel: .init(tr("action_cancel")) { onIntent(.deleteDismissed) }
            )
        }
    }
}

#Preview("Content · USD") {
    NavigationStack { ExpenseDetailScreen(state: ExpenseDetailPreviewData.usd, onIntent: { _ in }) }
}

#Preview("Revisions offline · rejected") {
    NavigationStack { ExpenseDetailScreen(state: ExpenseDetailPreviewData.rejectedOffline, onIntent: { _ in }) }
}

#Preview("Revisions error") {
    NavigationStack { ExpenseDetailScreen(state: ExpenseDetailPreviewData.revisionsFailed, onIntent: { _ in }) }
}

#Preview("Deleted") {
    NavigationStack { ExpenseDetailScreen(state: ExpenseDetailUiState(phase: .deleted), onIntent: { _ in }) }
}
