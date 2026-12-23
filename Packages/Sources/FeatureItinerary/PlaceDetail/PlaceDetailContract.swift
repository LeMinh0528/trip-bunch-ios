import CoreModel
import Foundation
import ItineraryDomain
import TripDomain

struct PlaceDetailUiState: Equatable {
    enum DayPurpose: Equatable { case move, schedule }

    var phase: LoadPhase = .loading
    var snapshot: ItinerarySnapshot?
    var placeId: PlaceID
    var isConfirmingDelete = false
    var dayPicker: DayPurpose?
    /// "Đặt ngày đi" tapped: SCR-004 edit opens once the day sheet is gone, and the sheet comes back after it.
    var opensTripEditOnDismiss = false
    var isWriting = false

    var place: Place? { snapshot?.places.first { $0.id == placeId } }
    var trip: Trip? { snapshot?.trip }
    /// "Chi phí dự kiến" card; nil when the place has no estimated cost.
    var costSummary: PlaceCostSummary? {
        guard let place, !place.estimatedCosts.isEmpty else { return nil }
        return snapshot?.costSummary(of: place)
    }

    private var permissions: ItineraryPermissions? { snapshot?.overview.permissions }
    private var me: MemberID? { snapshot?.me?.id }

    /// ✎: Owner in a day; creator or Owner in the Wishlist.
    /// TODO(domain): notes-only edit while settling (BR-MAP-01) needs a SavePlaceUseCase path; hidden until then.
    var canEdit: Bool {
        guard let place, let permissions, let me else { return false }
        return permissions.canEdit(place, me: me)
    }
    var canDelete: Bool {
        guard let place, let permissions, let me else { return false }
        return permissions.canEdit(place, me: me)
    }
    var canMoveDay: Bool { place?.isWishlist == false && permissions?.canEditItinerary == true }
    var canSchedule: Bool { place?.isWishlist == true && permissions?.canSchedule == true }
    var canVote: Bool { place?.isWishlist == true && permissions?.canVote == true && snapshot?.me?.isPlaceholder == false }
    var votedByMe: Bool { place.map { p in me.map { p.voterIds.contains($0) } ?? false } ?? false }
}

enum PlaceDetailIntent {
    case edit
    case requestDelete
    case confirmDelete
    case cancelDelete
    case requestMoveDay
    case requestSchedule
    case pickDay(DayID)
    case dismissDayPicker
    /// No-dates state of the day sheet: "Đặt ngày đi".
    case setDates
    /// The day sheet finished closing.
    case dayPickerDismissed
    /// SCR-004 edit closed (saved or not): reopen the day sheet with the new days.
    case tripEditClosed
    case toggleVote
    case openMap
    case openLink
    case openFailed(map: Bool)
    case openSyncStatus
    case back
}

enum PlaceDetailUiEffect: Sendable {
    case navigate(ItineraryRoute)
    /// `isMap` selects the E3 copy when nothing can open the URL.
    case openURL(URL, isMap: Bool)
    case openSyncStatus(TripID)
    case openTripEdit(TripID)
    case close
    /// "Đã đưa vào Ngày k" with "Xem" → that day.
    case moved(String, TripID, DayID)
    case snackbar(String)
}
