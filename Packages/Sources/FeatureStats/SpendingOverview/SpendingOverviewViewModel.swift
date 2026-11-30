import CoreModel
import CoreModelUI
import ExpenseDomain
import Foundation
import Presentation

@MainActor
final class SpendingOverviewViewModel: ObservableObject {
    @Published private(set) var state = SpendingOverviewUiState()
    let effects = EffectQueue<SpendingOverviewUiEffect>()
    private let getMySpending: GetMySpendingUseCase
    private let connectivity: any Connectivity
    private var loadTask: Task<Void, Never>?

    init(getMySpending: GetMySpendingUseCase, connectivity: any Connectivity) {
        self.getMySpending = getMySpending
        self.connectivity = connectivity
    }

    func observe() async {
        var first = true
        for await isOnline in connectivity.observeIsOnline() {
            let cameBack = isOnline && !state.isOnline
            state.isOnline = isOnline
            if first || cameBack {
                first = false
                change(period: state.period, anchor: state.anchor)
            }
        }
    }

    func send(_ intent: SpendingOverviewIntent) {
        switch intent {
        case .localeChanged(let firstWeekday):
            guard firstWeekday != state.weekStartsOn else { return }
            state.weekStartsOn = firstWeekday
            // Sent before `observe()` starts loading; a later change re-reads a week period.
            if loadTask != nil, state.period == .week { change(period: state.period, anchor: state.anchor) }
        case .selectPeriod(let period): change(period: period, anchor: state.anchor)
        case .previous: change(period: state.period, anchor: GetMySpendingUseCase.shift(period: state.period, anchor: state.anchor, by: -1))
        case .next:
            guard state.canGoNext else { return }
            change(period: state.period, anchor: GetMySpendingUseCase.shift(period: state.period, anchor: state.anchor, by: 1))
        case .backToCurrent: change(period: state.period, anchor: state.today)
        case .selectCurrency(let currency): state.selectedCurrency = currency
        case .retry: change(period: state.period, anchor: state.anchor)
        case .openTrip(let id): effects.send(.openTrip(id))
        }
    }

    /// Online: show the cached copy (if any) while fetching; a failure with an earlier period on screen keeps that
    /// period + E3. Offline: cached copy ("Cập nhật lúc …") or E7.
    private func change(period: StatsPeriod, anchor: LocalDate) {
        let previous = (period: state.period, anchor: state.anchor, overview: state.overview)
        state.period = period
        state.anchor = anchor
        state.selectedCurrency = nil
        loadTask?.cancel()
        loadTask = Task {
            let cached = await getMySpending.cached(period: period, anchor: anchor)
            state.overview = cached
            state.isStale = cached != nil
            state.loadError = nil
            guard state.isOnline else {
                state.loadError = cached == nil ? .offline : nil
                state.isLoading = false
                return
            }
            state.isLoading = cached == nil
            defer { state.isLoading = false }
            do {
                let overview = try await getMySpending(period: period, anchor: anchor, weekStartsOn: state.weekStartsOn)
                guard !Task.isCancelled else { return }
                state.overview = overview
                state.isStale = false
            } catch {
                guard !Task.isCancelled, cached == nil else { return }
                if let old = previous.overview {
                    state.period = previous.period
                    state.anchor = previous.anchor
                    state.overview = old
                    state.isStale = false
                    let failedLabel = SpendingOverviewUiState(period: period, anchor: anchor).rangeLabel
                    effects.send(.snackbar(ErrorText.e3(tr("spo_err_period", ["period": failedLabel]), error: error)))
                } else {
                    state.loadError = (error as? AppError)?.code ?? .server
                }
            }
        }
    }
}
