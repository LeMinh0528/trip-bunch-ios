import CoreModel
import Foundation
import ItineraryDomain
import Presentation

@MainActor
final class PlaceDetailViewModel: ObservableObject {
    @Published private(set) var state: PlaceDetailUiState
    let effects = EffectQueue<PlaceDetailUiEffect>()

    private let tripId: TripID
    private let observeItinerary: ObserveItineraryUseCase
    private let deletePlace: DeletePlaceUseCase
    private let movePlace: MovePlaceUseCase
    private let scheduleWishlist: ScheduleWishlistItemsUseCase
    private let toggleVote: TogglePlaceVoteUseCase

    init(
        tripId: TripID, placeId: PlaceID, observeItinerary: ObserveItineraryUseCase, deletePlace: DeletePlaceUseCase,
        movePlace: MovePlaceUseCase, scheduleWishlist: ScheduleWishlistItemsUseCase,
        toggleVote: TogglePlaceVoteUseCase
    ) {
        self.tripId = tripId
        self.observeItinerary = observeItinerary
        self.deletePlace = deletePlace
        self.movePlace = movePlace
        self.scheduleWishlist = scheduleWishlist
        self.toggleVote = toggleVote
        state = PlaceDetailUiState(placeId: placeId)
    }

    func observe() async {
        for await snapshot in ItinerarySnapshot.observe(tripId, using: observeItinerary) {
            state.snapshot = snapshot
            state.phase = state.place == nil ? .missing : .content
        }
    }

    func send(_ intent: PlaceDetailIntent) {
        switch intent {
        case .edit: effects.send(.navigate(.editItem(tripId, state.placeId)))
        case .requestDelete: state.isConfirmingDelete = true
        case .cancelDelete: state.isConfirmingDelete = false
        case .confirmDelete:
            state.isConfirmingDelete = false
            guard let trip = state.trip, let place = state.place else { return }
            let useCase = deletePlace
            perform(what: place.name, onSuccess: .close) { try await useCase(trip: trip, place: place) }
        case .requestMoveDay: state.dayPicker = .move
        case .requestSchedule: state.dayPicker = .schedule
        case .dismissDayPicker: state.dayPicker = nil
        case .setDates:
            state.opensTripEditOnDismiss = true
            state.dayPicker = nil
        case .dayPickerDismissed:
            guard state.opensTripEditOnDismiss else { return }
            state.opensTripEditOnDismiss = false
            effects.send(.openTripEdit(tripId))
        case .tripEditClosed: if state.canSchedule { state.dayPicker = .schedule }
        case .pickDay(let day): pick(day)
        case .toggleVote:
            guard let trip = state.trip, let place = state.place, let me = state.snapshot?.me else { return }
            let useCase = toggleVote
            perform(what: place.name) { try await useCase(trip: trip, place: place, me: me) }
        case .openMap:
            if let place = state.place, let url = Self.mapsURL(place) { effects.send(.openURL(url, isMap: true)) }
        case .openLink:
            if let url = state.place?.url { effects.send(.openURL(url, isMap: false)) }
        case .openFailed(let map):
            effects.send(.snackbar(tr(map ? "plc_err_open_map" : "plc_err_open_link")))
        case .openSyncStatus: effects.send(.openSyncStatus(tripId))
        case .back: effects.send(.close)
        }
    }

    private func pick(_ day: DayID) {
        guard let purpose = state.dayPicker, let trip = state.trip, let place = state.place,
              let dayIndex = state.snapshot?.day(day)?.index else { return }
        state.dayPicker = nil
        let moved = PlaceDetailUiEffect.moved(tr("plc_moved_snackbar", ["k": String(dayIndex)]), tripId, day)
        switch purpose {
        case .move:
            let useCase = movePlace
            perform(what: place.name, onSuccess: moved) {
                try await useCase(trip: trip, place: place.id, to: day, startMinute: place.startMinute)
            }
        case .schedule:
            let useCase = scheduleWishlist
            perform(what: place.name, onSuccess: moved) { try await useCase(trip: trip, places: [place.id], to: day) }
        }
    }

    /// `onSuccess`: effect sent once the write is done (`.close` after delete, `.moved` after a day change).
    private func perform(what: String, onSuccess: PlaceDetailUiEffect? = nil, _ work: @escaping @Sendable () async throws -> Void) {
        guard !state.isWriting else { return }
        state.isWriting = true
        Task {
            defer { state.isWriting = false }
            do {
                try await work()
                if let onSuccess { effects.send(onSuccess) }
            } catch {
                effects.send(.snackbar(ItineraryText.writeError(error, what: what)))
            }
        }
    }

    /// Apple Maps at the place's pin (`maps://?ll=&q=name`), else a search by address (`maps://?q=`, SCR-006 §2).
    static func mapsURL(_ place: Place) -> URL? {
        var components = URLComponents()
        components.scheme = "maps"
        components.host = ""
        if let location = place.location {
            components.queryItems = [
                URLQueryItem(name: "ll", value: "\(location.lat),\(location.lng)"), URLQueryItem(name: "q", value: place.name),
            ]
        } else if let address = place.address {
            components.queryItems = [URLQueryItem(name: "q", value: address)]
        } else {
            return nil
        }
        return components.url
    }
}
