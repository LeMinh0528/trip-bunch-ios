import CoreModel
import ExpenseDomain
import TripDomain

struct ExpenseDetailUiState: Equatable {
    enum Phase: Equatable { case loading, content, deleted }
    enum Revisions: Equatable { case loading, loaded([ExpenseRevision]), offline, failed }

    var phase: Phase = .loading
    var trip: Trip?
    var members: [TripMember] = []
    var expense: Expense?
    var revisions: Revisions = .loading
    var isOnline = true
    var showDeleteConfirm = false
    var isDeleting = false

    var canEdit: Bool {
        guard let trip, let expense else { return false }
        return ExpensePermissions.canEdit(expense, trip: trip, members: members)
    }
}

enum ExpenseDetailIntent {
    case edit
    case deleteTapped, deleteConfirmed, deleteDismissed
    case retryRevisions
    case openSyncStatus
    case back
}

enum ExpenseDetailUiEffect: Sendable {
    case openForm
    case openSyncStatus
    case close
    case snackbar(String, isError: Bool)
}
