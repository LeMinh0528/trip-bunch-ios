import CoreModel
import Foundation
import TripDomain

struct TripCalendarUiState: Equatable {
    var isLoading = true
    var loadError: String?
    var month: CalendarMonth
    var selectedDate: LocalDate?
    var trips: [Trip] = []
    var today: LocalDate
    /// Device first weekday (1 = Sunday … 7 = Saturday), sent by the view (`localeChanged`); Monday until then.
    var firstWeekday = 2
    var now = Date()

    var weeks: [CalendarWeek] { CalendarLayout.weeks(month: month, firstWeekday: firstWeekday, trips: trips, now: now) }

    /// Ongoing + upcoming, nearest start first; trips without dates last.
    var upcoming: [Trip] {
        trips.filter { !$0.isArchived && $0.phase(now: now) != .past }
            .sorted { ($0.startDate ?? LocalDate(year: 9999, month: 1, day: 1)) < ($1.startDate ?? LocalDate(year: 9999, month: 1, day: 1)) }
    }

    var selectedDayTrips: [Trip] {
        guard let selectedDate else { return [] }
        return trips.filter { !$0.isArchived && $0.calendarRange(now: now)?.contains(selectedDate) == true }
    }
}

enum TripCalendarIntent {
    case localeChanged(firstWeekday: Int)
    case previousMonth
    case nextMonth
    case today
    case selectDate(LocalDate)
    case openTrip(TripID)
    case createTapped
    case retry
}

enum TripCalendarUiEffect: Sendable {
    case openTrip(TripID)
    case createTrip
    case error(String)
}
