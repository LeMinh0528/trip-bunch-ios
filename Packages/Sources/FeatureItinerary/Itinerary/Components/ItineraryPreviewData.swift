import CoreModel
import ItineraryDomain

extension PreviewData {
    static func itinerary(
        _ snapshot: ItinerarySnapshot?, mode: ItineraryViewMode = .day, day: DayID? = day2, phase: LoadPhase = .content
    ) -> ItineraryUiState {
        var state = ItineraryUiState()
        state.phase = phase
        state.snapshot = snapshot
        state.viewMode = mode
        state.selectedDayId = day
        return state
    }

    static var itineraryLoading: ItineraryUiState { itinerary(nil, phase: .loading) }
    static var itineraryOwner: ItineraryUiState { itinerary(snapshot()) }
    static var itineraryOverlap: ItineraryUiState { itinerary(snapshot(), day: day1) }
    static var itineraryWholeTrip: ItineraryUiState { itinerary(snapshot(), mode: .trip) }
    static var itineraryEmptyOwner: ItineraryUiState { itinerary(snapshot(places: [])) }
    static var itineraryEmptyParticipant: ItineraryUiState { itinerary(snapshot(role: .participant, places: [])) }
    static var itineraryNoDatesOwner: ItineraryUiState { itinerary(snapshot(hasDates: false, places: []), day: nil) }
    static var itineraryNoDatesParticipant: ItineraryUiState { itinerary(snapshot(role: .participant, hasDates: false, places: []), day: nil) }
    static var itineraryLocked: ItineraryUiState { itinerary(snapshot(status: .settled, archived: true)) }
}
