import CoreModel
import Foundation

enum TripSettingsPreviewData {
    static let owner = TripSettingsUiState(
        tripId: PreviewSamples.dalat.id, isLoading: false, trip: PreviewSamples.dalat, members: PreviewSamples.members,
        rates: PreviewSamples.rates
    )

    static let participant: TripSettingsUiState = {
        var state = owner
        state.trip = PreviewSamples.phuQuoc
        return state
    }()

    static let archived: TripSettingsUiState = {
        var state = owner
        var trip = PreviewSamples.sapa
        trip.myRole = .owner
        state.trip = trip
        return state
    }()

    static let offline: TripSettingsUiState = {
        var state = owner
        state.isOnline = false
        return state
    }()
}
