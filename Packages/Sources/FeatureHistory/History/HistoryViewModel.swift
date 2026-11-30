import CoreModel
import CoreModelUI
import Foundation
import HistoryDomain
import Presentation
import TripDomain

@MainActor
final class HistoryViewModel: ObservableObject {
    @Published private(set) var state = HistoryUiState()
    let effects = EffectQueue<HistoryUiEffect>()
    private let tripId: TripID
    private let observeTripMembers: ObserveTripMembersUseCase
    private let loadHistory: LoadHistoryUseCase
    private let connectivity: any Connectivity
    private var hasLoaded = false
    /// Filter change / retry in flight: a newer one cancels it, so an older page never lands over a newer filter.
    private var loadTask: Task<Void, Never>?
    private var loadMoreTask: Task<Void, Never>?
    /// Filter of the entries on screen (a failed filter change goes back to it).
    private var shownFilter = HistoryFilter()

    init(
        tripId: TripID, observeTripMembers: ObserveTripMembersUseCase, loadHistory: LoadHistoryUseCase,
        connectivity: any Connectivity
    ) {
        self.tripId = tripId
        self.observeTripMembers = observeTripMembers
        self.loadHistory = loadHistory
        self.connectivity = connectivity
    }

    func observe() async {
        let source = combineLatest(observeTripMembers(tripId), connectivity.observeIsOnline())
        for await (tripMembers, isOnline) in source {
            let (trip, members) = (tripMembers.trip, tripMembers.members)
            if let trip { state.timeZone = trip.timeZone }
            state.members = members
            state.isOnline = isOnline
            if !hasLoaded || (isOnline && state.isStale) {
                hasLoaded = true
                await reload(filter: state.filter)
            }
        }
    }

    func send(_ intent: HistoryIntent) {
        switch intent {
        case .retry:
            let filter = state.filter
            replaceLoad { await self.reload(filter: filter) }
        case .selectCategory(let category):
            var filter = state.filter
            filter.category = category
            changeFilter(filter)
        case .openActorPicker: state.showsActorPicker = true
        case .dismissActorPicker: state.showsActorPicker = false
        case .selectActor(let member):
            state.showsActorPicker = false
            var filter = state.filter
            filter.actorMemberId = member
            changeFilter(filter)
        case .toggleGroup(let id):
            if state.expanded.contains(id) { state.expanded.remove(id) } else { state.expanded.insert(id) }
        case .open(let entry):
            if entry.isOpenable { effects.send(.open(entry)) }
        case .loadMore: loadMore()
        }
    }

    /// Filters are server-side: offline keeps the cached page and explains why (E2).
    private func changeFilter(_ filter: HistoryFilter) {
        guard filter != state.filter else { return }
        guard state.isOnline else {
            effects.send(.snackbar(tr("his_filter_need_network"), retry: nil))
            return
        }
        state.filter = filter
        replaceLoad {
            do {
                try await self.load(filter: filter)
            } catch is CancellationError {
                // A newer filter took over.
            } catch {
                self.state.filter = self.shownFilter
                self.effects.send(.snackbar(ErrorText.e3(tr("his_err_filter"), error: error), retry: nil))
            }
        }
    }

    private func replaceLoad(_ work: @escaping @MainActor () async -> Void) {
        loadTask?.cancel()
        loadMoreTask?.cancel()
        state.isLoadingMore = false
        loadTask = Task { await work() }
    }

    private func reload(filter: HistoryFilter) async {
        if state.entries.isEmpty { state.isLoading = true }
        do {
            try await load(filter: filter)
            state.loadError = nil
        } catch is CancellationError {
            state.isLoading = false
            return
        } catch {
            if let cached = await loadHistory.cached(tripId) {
                apply(cached, appending: false)
            } else if state.entries.isEmpty {
                state.loadError = (error as? AppError)?.code ?? .server
            }
        }
        state.isLoading = false
    }

    private func load(filter: HistoryFilter) async throws {
        guard state.isOnline else { throw AppError(.offline) }
        let page = try await loadHistory(tripId, filter: filter, cursor: nil)
        try Task.checkCancellation()
        apply(page, appending: false)
        shownFilter = filter
    }

    private func loadMore() {
        guard let cursor = state.nextCursor, !state.isLoadingMore, !state.isStale else { return }
        guard state.isOnline else {
            effects.send(.snackbar(tr("his_load_more_need_network"), retry: nil))
            return
        }
        state.isLoadingMore = true
        let filter = state.filter
        loadMoreTask = Task {
            do {
                let page = try await loadHistory(tripId, filter: filter, cursor: cursor)
                try Task.checkCancellation()
                apply(page, appending: true)
                state.loadMoreFailed = false
            } catch is CancellationError {
                return  // a filter change reset the list (and `isLoadingMore`)
            } catch {
                state.loadMoreFailed = true
            }
            state.isLoadingMore = false
        }
    }

    private func apply(_ page: HistoryPage, appending: Bool) {
        state.entries = appending ? state.entries + page.entries : page.entries
        state.nextCursor = page.nextCursor
        state.isStale = page.isStale
    }
}
