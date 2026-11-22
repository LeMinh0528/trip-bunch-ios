import CoreModel
import Foundation
import ItineraryDomain
import TripDomain

/// Opened from an empty timeline slot: pick exactly one item for this day / start time.
struct WishlistTarget: Equatable {
    let dayId: DayID
    let startMinute: Int?
}

enum WishlistSort: Equatable { case popular, newest }

struct WishlistUiState: Equatable {
    var phase: LoadPhase = .loading
    var snapshot: ItinerarySnapshot?
    var target: WishlistTarget?
    var sort: WishlistSort = .popular
    var mineOnly = false
    var category: ExpenseCategory?
    var isSelecting = false
    var selected: [PlaceID] = []
    var isScheduledExpanded = false
    var isSortSheetOpen = false
    var isCategorySheetOpen = false
    var isDayPickerOpen = false
    var isWriting = false

    var permissions: ItineraryPermissions? { snapshot?.overview.permissions }
    var me: TripMember? { snapshot?.me }
    var canSelect: Bool { permissions?.canSchedule == true && !allPending.isEmpty }
    var canAdd: Bool { permissions?.canAddToWishlist == true && !isSelecting }

    /// "Chờ Owner chọn", unfiltered.
    var allPending: [Place] {
        (snapshot?.overview.wishlist ?? []).filter { $0.kind == .place }.sorted(by: sortOrder)
    }

    /// Filters apply outside selection mode only (SCR-029 §1.1).
    var pending: [Place] {
        guard !isSelecting else { return allPending }
        return allPending.filter { place in
            (!mineOnly || place.createdBy == me?.id) && (category == nil || place.category == category)
        }
    }

    var scheduled: [Place] {
        (snapshot?.places ?? []).filter { $0.fromWishlist && $0.dayId != nil && $0.kind == .place }
            .sorted { ($0.createdAt) > ($1.createdAt) }
    }

    var targetDay: TripDay? { snapshot?.day(target?.dayId) }

    private func sortOrder(_ lhs: Place, _ rhs: Place) -> Bool {
        if sort == .popular && lhs.voterIds.count != rhs.voterIds.count { return lhs.voterIds.count > rhs.voterIds.count }
        return lhs.createdAt > rhs.createdAt
    }
}

enum WishlistIntent {
    case startSelection
    case exitSelection
    case toggleSelect(PlaceID)
    case openPlace(PlaceID)
    case add
    case openSort
    case setSort(WishlistSort)
    case closeSort
    case toggleMine
    case openCategory
    case setCategory(ExpenseCategory?)
    case closeCategory
    case toggleVote(PlaceID)
    case toggleScheduled
    case confirmSelection
    case pickDay(DayID)
    case closeDayPicker
}

enum WishlistUiEffect: Sendable {
    case navigate(ItineraryRoute)
    case close
    /// "Đã đưa n mục vào Ngày k" with "Xem" → that day.
    case moved(String, TripID, DayID)
    case snackbar(String)
}
