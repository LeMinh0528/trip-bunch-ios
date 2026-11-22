import CoreModel
import CoreModelUI
import DesignSystem
import Foundation
import HistoryDomain
import TripDomain

@MainActor
final class HistoryViewModel: ObservableObject {
    @Published private(set) var state = HistoryUiState()
    let effects = EffectQueue<HistoryUiEffect>()
    private let tripId: TripID
    private let deps: HistoryDependencies
    private var hasLoaded = false

    init(tripId: TripID, dependencies: HistoryDependencies) {
        self.tripId = tripId
        deps = dependencies
    }

    func observe() async {
        let source = combineLatest(
            deps.trips.observeTrip(tripId), deps.members.observeMembers(tripId), deps.connectivity.observeIsOnline()
        )
        for await (trip, members, isOnline) in source {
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
        case .retry: Task { await reload(filter: state.filter) }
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
        Task {
            let previous = state.filter
            state.filter = filter
            do {
                try await load(filter: filter)
            } catch {
                state.filter = previous
                effects.send(.snackbar(ErrorText.e3(tr("his_err_filter"), error: error), retry: nil))
            }
        }
    }

    private func reload(filter: HistoryFilter) async {
        if state.entries.isEmpty { state.isLoading = true }
        do {
            try await load(filter: filter)
            state.loadError = nil
        } catch {
            if let cached = await deps.loadHistory.cached(tripId) {
                apply(cached, appending: false)
            } else if state.entries.isEmpty {
                state.loadError = (error as? AppError)?.code ?? .server
            }
        }
        state.isLoading = false
    }

    private func load(filter: HistoryFilter) async throws {
        guard state.isOnline else { throw AppError(.offline) }
        let page = try await deps.loadHistory(tripId, filter: filter, cursor: nil)
        apply(page, appending: false)
    }

    private func loadMore() {
        guard let cursor = state.nextCursor, !state.isLoadingMore, !state.isStale else { return }
        guard state.isOnline else {
            effects.send(.snackbar(tr("his_load_more_need_network"), retry: nil))
            return
        }
        state.isLoadingMore = true
        let filter = state.filter
        Task {
            defer { state.isLoadingMore = false }
            do {
                apply(try await deps.loadHistory(tripId, filter: filter, cursor: cursor), appending: true)
                state.loadMoreFailed = false
            } catch {
                state.loadMoreFailed = true
            }
        }
    }

    private func apply(_ page: HistoryPage, appending: Bool) {
        state.entries = appending ? state.entries + page.entries : page.entries
        state.nextCursor = page.nextCursor
        state.isStale = page.isStale
    }
}
