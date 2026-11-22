import CoreModel
import Foundation

enum TripCalendarPreviewData {
    private static let base = TripCalendarUiState(
        isLoading: false, month: CalendarMonth(containing: PreviewSamples.today), trips: PreviewSamples.all,
        today: PreviewSamples.today, firstWeekday: 2
    )

    static let content = base
    static let daySelected: TripCalendarUiState = {
        var state = base
        state.selectedDate = PreviewSamples.today
        return state
    }()
    static let empty: TripCalendarUiState = {
        var state = base
        state.trips = [PreviewSamples.sapa]
        return state
    }()
    static let loading = TripCalendarUiState(month: base.month, today: base.today, firstWeekday: 2)
}
