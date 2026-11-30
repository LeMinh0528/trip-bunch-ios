import CoreModel
import CoreModelUI
import ExpenseDomain
import Foundation
import Presentation
import TripDomain

@MainActor
final class ExpenseDetailViewModel: ObservableObject {
    @Published private(set) var state = ExpenseDetailUiState()
    let effects = EffectQueue<ExpenseDetailUiEffect>()
    let tripId: TripID
    let expenseId: ExpenseID
    private let observeTripMembers: ObserveTripMembersUseCase
    private let expenses: any ExpenseRepository
    private let connectivity: any Connectivity
    private let revisions: GetExpenseRevisionsUseCase
    private let deleteExpense: DeleteExpenseUseCase

    init(
        tripId: TripID, expenseId: ExpenseID, observeTripMembers: ObserveTripMembersUseCase,
        expenses: any ExpenseRepository, connectivity: any Connectivity, revisions: GetExpenseRevisionsUseCase,
        deleteExpense: DeleteExpenseUseCase
    ) {
        self.tripId = tripId
        self.expenseId = expenseId
        self.observeTripMembers = observeTripMembers
        self.expenses = expenses
        self.connectivity = connectivity
        self.revisions = revisions
        self.deleteExpense = deleteExpense
    }

    func observe() async {
        async let main: Void = observeExpense()
        async let online: Void = observeOnline()
        async let conflicts: Void = observeTakenLatest()
        _ = await (main, online, conflicts)
    }

    /// My queued edit lost to a newer one (409): the screen already shows the server's version (FR-SYNC-04).
    private func observeTakenLatest() async {
        for await id in expenses.observeTakenLatest(tripId) where id == expenseId {
            effects.send(.snackbar(tr("sync_taken_latest"), isError: false))
        }
    }

    private func observeExpense() async {
        let stream = combineLatest(observeTripMembers(tripId), expenses.observeExpense(expenseId))
        for await (tripMembers, expense) in stream {
            let (trip, members) = (tripMembers.trip, tripMembers.members)
            // Someone else changed it while we were looking: we show the latest (no compare UI, 2026-11-19).
            if let previous = state.expense, let expense, expense.version > previous.version,
               expense.syncStatus == .synced, previous.syncStatus == .synced {
                effects.send(.snackbar(tr("sync_taken_latest"), isError: false))
            }
            state.trip = trip
            state.members = members
            state.expense = expense
            if expense == nil && !state.isDeleting { state.phase = .deleted } else if expense != nil { state.phase = .content }
        }
    }

    private func observeOnline() async {
        for await online in connectivity.observeIsOnline() {
            state.isOnline = online
            if online, state.revisions != .failed, !isLoaded { await loadRevisions() }
            if !online, !isLoaded { state.revisions = .offline }
        }
    }

    private var isLoaded: Bool {
        if case .loaded = state.revisions { return true }
        return false
    }

    private func loadRevisions() async {
        state.revisions = .loading
        do {
            state.revisions = .loaded(try await revisions(expenseId))
        } catch is CancellationError {
            return  // screen closed (`.task` cancelled)
        } catch {
            state.revisions = ErrorText.isOffline(error) ? .offline : .failed
        }
    }

    func send(_ intent: ExpenseDetailIntent) {
        switch intent {
        case .edit: effects.send(.openForm)
        case .deleteTapped: state.showDeleteConfirm = true
        case .deleteDismissed: state.showDeleteConfirm = false
        case .deleteConfirmed: delete()
        case .retryRevisions: Task { await loadRevisions() }
        case .openSyncStatus: effects.send(.openSyncStatus)
        case .back: effects.send(.close)
        }
    }

    private func delete() {
        state.showDeleteConfirm = false
        guard let expense = state.expense, let trip = state.trip, !state.isDeleting else { return }
        state.isDeleting = true
        let members = state.members
        Task {
            do {
                try await deleteExpense(expense, trip: trip, members: members)
                effects.send(.close)
            } catch {
                state.isDeleting = false
                effects.send(.snackbar(tr("err_local_write_failed"), isError: true))
            }
        }
    }
}
