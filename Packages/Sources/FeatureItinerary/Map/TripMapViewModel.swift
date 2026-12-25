import CoreModel
import Foundation
import ItineraryDomain
import Presentation

/// SCR-038 trip map: pins of every located place, chip filter, "Chưa có vị trí" list with "Đặt ghim".
@MainActor
final class TripMapViewModel: ObservableObject {
    @Published private(set) var state = TripMapUiState()
    let effects = EffectQueue<TripMapUiEffect>()

    private let tripId: TripID
    private let initialDay: DayID?
    private let observeItinerary: ObserveItineraryUseCase
    private let setLocation: SetPlaceLocationUseCase

    init(tripId: TripID, initialDay: DayID?, observeItinerary: ObserveItineraryUseCase, setLocation: SetPlaceLocationUseCase) {
        self.tripId = tripId
        self.initialDay = initialDay
        self.observeItinerary = observeItinerary
        self.setLocation = setLocation
    }

    func observe() async {
        for await snapshot in ItinerarySnapshot.observe(tripId, using: observeItinerary) {
            let first = state.phase == .loading
            state.snapshot = snapshot
            state.phase = snapshot == nil ? .missing : .content
            if first, let day = initialDay, state.days.contains(where: { $0.id == day }) { state.filter = .day(day) }
            if case .day(let id) = state.filter, !state.days.contains(where: { $0.id == id }) { state.filter = .all }
            if state.selectedStop == nil { state.selected = nil }
        }
    }

    func send(_ intent: TripMapIntent) {
        switch intent {
        case .setFilter(let filter):
            state.filter = filter
            // A day shows its card pager: start on the first place; elsewhere nothing is selected.
            state.selected = filter == .all || filter == .wishlist ? nil : state.visible.first?.id
        case .select(let id): state.selected = id
        case .openPlace(let id): effects.send(.navigate(.place(tripId, id)))
        case .directions(let id):
            if let place = state.stops.first(where: { $0.id == id })?.place, let url = PlaceDetailViewModel.mapsURL(place) {
                effects.send(.openURL(url))
            }
        case .openUnlocated: state.isUnlocatedSheetOpen = true
        case .closeUnlocated: state.isUnlocatedSheetOpen = false
        case .startPinning(let id):
            state.isUnlocatedSheetOpen = false
            state.pinning = id
        case .cancelPinning: state.pinning = nil
        case .confirmPin(let point): pin(point)
        case .back: effects.send(.close)
        }
    }

    private func pin(_ point: GeoPoint) {
        guard let place = state.pinningStop?.place, let trip = state.snapshot?.trip else { return }
        state.pinning = nil
        let useCase = setLocation
        Task {
            do {
                try await useCase(trip: trip, place: place, location: GeoPoint(lat: point.lat, lng: point.lng, manual: true))
                state.selected = place.id
            } catch {
                effects.send(.snackbar(ItineraryText.writeError(error, what: place.name)))
            }
        }
    }
}
