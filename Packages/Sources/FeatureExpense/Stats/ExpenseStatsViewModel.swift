import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import Foundation
import TripDomain

@MainActor
final class ExpenseStatsViewModel: ObservableObject {
    @Published private(set) var state = ExpenseStatsUiState()
    let effects = EffectQueue<ExpenseStatsUiEffect>()
    private let tripId: TripID
    private let deps: ExpenseDependencies

    init(tripId: TripID, dependencies: ExpenseDependencies) {
        self.tripId = tripId
        deps = dependencies
    }

    func observe() async {
        async let data: Void = observeData()
        async let online: Void = observeOnline()
        _ = await (data, online)
    }

    /// Local data for the CSV (works offline).
    private func observeData() async {
        let stream = combineLatest(
            deps.trips.observeTrip(tripId), deps.members.observeMembers(tripId),
            deps.expenses.observeExpenses(tripId), deps.observeBalances(tripId)
        )
        for await (trip, members, expenses, balances) in stream {
            state.trip = trip
            if let trip, let balances {
                state.csv = CsvExport.make(trip: trip, members: members, expenses: expenses, balances: balances)
            }
        }
    }

    private func observeOnline() async {
        for await online in deps.connectivity.observeIsOnline() {
            state.isOnline = online
            switch state.chart {
            case .loaded, .failed: break
            case .loading, .offline:
                if online { await loadChart() } else { state.chart = .offline }
            }
        }
    }

    private func loadChart() async {
        state.chart = .loading
        do {
            state.chart = .loaded(try await deps.stats(tripId))
        } catch {
            state.chart = ErrorText.isOffline(error) ? .offline : .failed
        }
    }

    func send(_ intent: ExpenseStatsIntent) {
        switch intent {
        case .retryChart: Task { await loadChart() }
        case .exportPdf: exportPdf()
        case .openPdf: if case .ready(let url) = state.pdf { effects.send(.openURL(url)) }
        }
    }

    private func exportPdf() {
        guard state.isOnline, state.pdf != .generating else { return }
        state.pdf = .generating
        Task {
            do {
                let job = try await deps.requestReport(tripId)
                if case .ready(let url) = job.status {
                    state.pdf = .ready(url)
                    effects.send(.openURL(url))
                } else {
                    state.pdf = .idle
                    effects.send(.snackbar(ErrorText.e3(tr("sta_pdf_failed"), error: AppError(.server)), retry: true))
                }
            } catch {
                state.pdf = .idle
                effects.send(.snackbar(ErrorText.e3(tr("sta_pdf_failed"), error: error), retry: true))
            }
        }
    }
}
