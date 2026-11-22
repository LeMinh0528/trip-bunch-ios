import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import Foundation
import TripDomain

@MainActor
final class ExpenseDetailViewModel: ObservableObject {
    @Published private(set) var state = ExpenseDetailUiState()
    let effects = EffectQueue<ExpenseDetailUiEffect>()
    let tripId: TripID
    let expenseId: ExpenseID
    private let deps: ExpenseDependencies

    init(tripId: TripID, expenseId: ExpenseID, dependencies: ExpenseDependencies) {
        self.tripId = tripId
        self.expenseId = expenseId
        deps = dependencies
    }

    func observe() async {
        async let main: Void = observeExpense()
        async let online: Void = observeOnline()
        _ = await (main, online)
    }

    private func observeExpense() async {
        let stream = combineLatest(
            deps.trips.observeTrip(tripId), deps.members.observeMembers(tripId), deps.expenses.observeExpense(expenseId)
        )
        for await (trip, members, expense) in stream {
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
        for await online in deps.connectivity.observeIsOnline() {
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
            state.revisions = .loaded(try await deps.revisions(expenseId))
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
                try await deps.deleteExpense(expense, trip: trip, members: members)
                effects.send(.close)
            } catch {
                state.isDeleting = false
                effects.send(.snackbar(tr("err_local_write_failed"), isError: true))
            }
        }
    }
}
