import CoreModel
import TripDomain

enum TripListFilter: Int, CaseIterable {
    case all, favorites, archived
}

struct TripListUiState: Equatable {
    var isLoading = true
    /// E7 body when the first load failed with nothing on the device.
    var loadError: String?
    var filter: TripListFilter = .all
    var list: TripList?
    var isGuest = false
    var isFabMenuOpen = false

    /// FAB "+" only when the user has at least one trip (including archived), on every tab.
    var showsFab: Bool { list?.hasAnyTrip == true }
}

enum TripListIntent {
    case selectFilter(TripListFilter)
    case openTrip(TripID)
    case toggleFavorite(Trip)
    case undoUnfavorite(TripID)
    case openCalendar
    case toggleFabMenu
    case dismissFabMenu
    case scanTapped
    case pasteLinkTapped
    case createTapped
    case guestBannerTapped
    case refresh
    case retry
}

enum TripListDestination: Sendable {
    case trip(TripID), calendar, create, scan, pasteLink, upgrade
}

enum TripListUiEffect: Sendable {
    case navigate(TripListDestination)
    case unfavorited(TripID)
    case error(String)
}
