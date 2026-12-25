import CoreModel
import ItineraryDomain

enum ItineraryViewMode: Int, Equatable {
    case day, trip
}

/// Identifiable wrapper for the "+n" overflow sheet.
struct OverflowSelection: Identifiable, Equatable {
    let overflow: DayTimeline.Overflow
    let dayIndex: Int
    var id: Int { overflow.start }
}

/// Which place a picker sheet acts on.
struct PlacePicker: Identifiable, Equatable {
    enum Kind: Equatable { case time, day }
    let placeId: PlaceID
    let kind: Kind
    let currentMinute: Int?
    var id: String { "\(placeId.rawValue)-\(kind)" }
}

struct ItineraryUiState: Equatable {
    var phase: LoadPhase = .loading
    var snapshot: ItinerarySnapshot?
    var viewMode: ItineraryViewMode = .day
    var selectedDayId: DayID?
    var isOnline = true
    var isAddingDay = false
    /// Owner tapped an empty slot: start minute rounded down to 5.
    var slotPromptMinute: Int?
    var overflow: OverflowSelection?
    /// "Toàn chuyến" day tapped: its full-screen sheet (FR-39), view mode unchanged.
    var daySheet: DayID?
    /// "+ Thêm hoạt động" in an empty day sheet: SCR-007 opens for this day once the sheet is gone.
    var addsToDayOnDismiss: DayID?
    var picker: PlacePicker?

    var overview: ItineraryOverview? { snapshot?.overview }
    var permissions: ItineraryPermissions? { overview?.permissions }
    var selectedDay: ItineraryOverview.DayPlan? {
        overview?.days.first { $0.id == selectedDayId } ?? overview?.days.first
    }
    var daySheetPlan: ItineraryOverview.DayPlan? { daySheet.flatMap { id in overview?.days.first { $0.id == id } } }
    var hasDates: Bool { overview?.trip.startDate != nil && overview?.days.isEmpty == false }
    var wishlistCount: Int { overview?.wishlist.filter { $0.kind == .place }.count ?? 0 }
    /// FAB "+ Thêm": Owner only, empty states and no-dates trips included (Participants add via the Muốn đi card).
    var canAdd: Bool { permissions?.canEditItinerary == true }
    var canAddDay: Bool { overview?.canAddDay == true }
}

enum ItineraryIntent {
    case selectMode(ItineraryViewMode)
    case selectDay(DayID)
    case openWishlist
    /// Map button beside the view switch → SCR-038 (By-day mode opens on the day being viewed).
    case openMap
    case openPlace(PlaceID)
    case openDayBudget
    /// FAB "+ Thêm" (no dates: dayId nil → Muốn đi).
    case addItem
    case setDate
    case addDay
    case tapSlot(minute: Int)
    case slotAddNew
    case slotFromWishlist
    case dismissSlot
    case openOverflow(DayTimeline.Overflow)
    case dismissOverflow
    case openDaySheet(DayID)
    case dismissDaySheet
    /// Empty day sheet, Owner: "+ Thêm hoạt động".
    case addToDay(DayID)
    case daySheetDismissed
    case requestSetTime(PlaceID)
    case requestMoveDay(PlaceID)
    /// nil = "Bỏ" in the start wheel.
    case pickTime(Int?)
    case pickDay(DayID)
    case clearTime(PlaceID)
    /// Owner dropped a "Chưa xếp giờ" item on the hour axis (minute already on the 5-minute grid).
    case dropOnAxis(PlaceID, minute: Int)
    case moveToWishlist(PlaceID)
    case dismissPicker
}

enum ItineraryUiEffect: Sendable {
    case navigate(ItineraryRoute)
    case openDayBudget(TripID, DayID)
    case openTripEdit(TripID)
    case snackbar(String)
}
