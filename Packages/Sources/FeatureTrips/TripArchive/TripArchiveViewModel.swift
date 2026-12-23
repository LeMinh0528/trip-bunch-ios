import CoreModel
import Foundation
import Presentation
import TripDomain

@MainActor
final class TripArchiveViewModel: ObservableObject {
    @Published private(set) var state = TripArchiveUiState()
    let effects = EffectQueue<TripArchiveUiEffect>()

    private let observeList: ObserveTripListUseCase
    private let toggleFavorite: ToggleFavoriteUseCase

    init(observeList: ObserveTripListUseCase, toggleFavorite: ToggleFavoriteUseCase) {
        self.observeList = observeList
        self.toggleFavorite = toggleFavorite
    }

    /// Same stream as the Home list; no empty state: the screen closes once nothing is archived.
    func observe() async {
        for await list in observeList() {
            state.trips = list.archived
            state.isLoading = false
            if list.archived.isEmpty {
                effects.send(.close)
                return
            }
        }
    }

    func send(_ intent: TripArchiveIntent) {
        switch intent {
        case .openTrip(let id): effects.send(.openTrip(id))
        case .toggleFavorite(let trip):
            // Offline-capable write (outbox): no network check.
            Task {
                do {
                    try await toggleFavorite(trip.id, isFavorite: !trip.isFavorite)
                } catch {
                    effects.send(.error(tr("err_local_write_failed")))
                }
            }
        }
    }
}
