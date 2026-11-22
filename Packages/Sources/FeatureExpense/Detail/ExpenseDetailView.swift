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
            case .loading: LoadingState().frame(maxHeight: .infinity, alignment: .top)
            case .deleted:
                EmptyState(illustration: Illustration(Icon.receipt), title: tr("exd_err_deleted"),
                           message: tr("exd_err_deleted_body")) {
                    PrimaryButton(tr("action_back")) { onIntent(.back) }
                }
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
        .background(AppColor.background)
        .topBar(state.expense?.title ?? "")
        .toolbar {
            if state.canEdit && state.phase == .content {
                ToolbarItemGroup(placement: .primaryAction) {
                    TopBarIconButton(Icon.edit, accessibilityLabel: tr("exd_edit")) { onIntent(.edit) }
                    Menu {
                        Button(tr("exd_delete"), role: .destructive) { onIntent(.deleteTapped) }
                    } label: {
                        Image(systemName: Icon.more).frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                    }
                    .accessibilityLabel(tr("action_more"))
                }
            }
        }
        .confirmationDialog(
            tr("exd_delete_confirm"),
            isPresented: Binding(get: { state.showDeleteConfirm }, set: { if !$0 { onIntent(.deleteDismissed) } }),
            titleVisibility: .visible
        ) {
            Button(tr("action_delete"), role: .destructive) { onIntent(.deleteConfirmed) }
            Button(tr("action_cancel"), role: .cancel) { onIntent(.deleteDismissed) }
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
