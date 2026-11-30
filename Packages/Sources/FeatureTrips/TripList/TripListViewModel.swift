import CoreModel
import CoreModelUI
import Foundation
import Presentation
import TripDomain
import UserDomain

@MainActor
final class TripListViewModel: ObservableObject {
    @Published private(set) var state = TripListUiState()
    let effects = EffectQueue<TripListUiEffect>()

    private let observeList: ObserveTripListUseCase
    private let toggleFavorite: ToggleFavoriteUseCase
    private let trips: any TripRepository
    private let auth: any AuthRepository

    init(
        observeList: ObserveTripListUseCase, toggleFavorite: ToggleFavoriteUseCase, trips: any TripRepository,
        auth: any AuthRepository
    ) {
        self.observeList = observeList
        self.toggleFavorite = toggleFavorite
        self.trips = trips
        self.auth = auth
    }

    /// The list arrives after the first load from the server; a failed first load shows the error state (E7).
    func observeTrips() async {
        refresh()
        for await list in observeList() {
            state.list = list
            state.isLoading = false
            state.loadError = nil
        }
    }

    func observeSession() async {
        for await user in auth.observeSession() { state.isGuest = user?.isGuest ?? false }
    }

    func send(_ intent: TripListIntent) {
        switch intent {
        case .selectFilter(let filter): state.filter = filter
        case .openTrip(let id): effects.send(.navigate(.trip(id)))
        case .toggleFavorite(let trip): setFavorite(trip.id, !trip.isFavorite)
        case .undoUnfavorite(let id): setFavorite(id, true)
        case .openCalendar: effects.send(.navigate(.calendar))
        case .toggleFabMenu: state.isFabMenuOpen.toggle()
        case .dismissFabMenu: state.isFabMenuOpen = false
        case .scanTapped: closeMenu(then: .scan)
        case .pasteLinkTapped: closeMenu(then: .pasteLink)
        case .createTapped: closeMenu(then: .create)
        case .guestBannerTapped: effects.send(.navigate(.upgrade))
        case .refresh, .retry: refresh()
        }
    }

    private func closeMenu(then destination: TripListDestination) {
        state.isFabMenuOpen = false
        effects.send(.navigate(destination))
    }

    /// Offline-capable write (outbox): no network check.
    private func setFavorite(_ id: TripID, _ isFavorite: Bool) {
        Task {
            do {
                try await toggleFavorite(id, isFavorite: isFavorite)
                if !isFavorite && state.filter == .favorites { effects.send(.unfavorited(id)) }
            } catch {
                effects.send(.error(tr("err_local_write_failed")))
            }
        }
    }

    private func refresh() {
        Task {
            do {
                try await trips.refresh()
            } catch {
                if state.list == nil {
                    state.isLoading = false
                    state.loadError = ErrorText.loadBody(error)
                } else {
                    effects.send(.error(ErrorText.e3(tr("trl_err_refresh"), error: error)))
                }
            }
        }
    }
}
