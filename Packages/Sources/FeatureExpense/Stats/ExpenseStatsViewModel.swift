import CoreModel
import CoreModelUI
import ExpenseDomain
import Foundation
import Presentation
import SettlementDomain
import TripDomain

@MainActor
final class ExpenseStatsViewModel: ObservableObject {
    @Published private(set) var state = ExpenseStatsUiState()
    let effects = EffectQueue<ExpenseStatsUiEffect>()
    private let tripId: TripID
    private let observeTripExpenses: ObserveTripExpensesUseCase
    private let connectivity: any Connectivity
    private let stats: GetExpenseStatsUseCase
    private let requestReport: RequestTripReportUseCase
    private let exportCsv: ExportTripCsvUseCase

    init(
        tripId: TripID, observeTripExpenses: ObserveTripExpensesUseCase, connectivity: any Connectivity,
        stats: GetExpenseStatsUseCase, requestReport: RequestTripReportUseCase, exportCsv: ExportTripCsvUseCase
    ) {
        self.tripId = tripId
        self.observeTripExpenses = observeTripExpenses
        self.connectivity = connectivity
        self.stats = stats
        self.requestReport = requestReport
        self.exportCsv = exportCsv
    }

    func observe() async {
        async let data: Void = observeData()
        async let online: Void = observeOnline()
        _ = await (data, online)
    }

    /// Local data for the CSV (works offline).
    private func observeData() async {
        for await data in observeTripExpenses(tripId) {
            state.trip = data.trip
            if let trip = data.trip, let balances = data.balances {
                state.csv = CsvExport.make(
                    trip: trip, members: data.members, expenses: data.expenses, balances: balances, using: exportCsv
                )
            }
        }
    }

    private func observeOnline() async {
        for await online in connectivity.observeIsOnline() {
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
            state.chart = .loaded(try await stats(tripId))
        } catch is CancellationError {
            return  // screen closed (`.task` cancelled)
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
                let job = try await requestReport(tripId)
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
