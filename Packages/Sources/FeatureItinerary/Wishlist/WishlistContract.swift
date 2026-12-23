import CoreModel
import DesignSystem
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
    /// "Ai muốn đi" sheet of this item.
    var votersPlaceId: PlaceID?
    /// "Đặt ngày đi" tapped: SCR-004 edit opens once the day sheet is gone, and the sheet comes back after it.
    var opensTripEditOnDismiss = false
    var isWriting = false

    var permissions: ItineraryPermissions? { snapshot?.overview.permissions }
    var me: TripMember? { snapshot?.me }
    /// Hidden when the filters leave nothing to pick.
    var canSelect: Bool { permissions?.canSchedule == true && !pending.isEmpty }
    var canAdd: Bool { permissions?.canAddToWishlist == true && !isSelecting }
    /// No item at all, scheduled ones included: the empty block replaces chips, "Chọn" and the FAB.
    var isEmpty: Bool { allPending.isEmpty && scheduled.isEmpty }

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

    /// "Ai muốn đi": me first when I voted, then the latest vote first (`voterIds` order).
    var voters: [MemberID] {
        guard let place = snapshot?.places.first(where: { $0.id == votersPlaceId }) else { return [] }
        guard let me = me?.id, place.voterIds.contains(me) else { return place.voterIds }
        return [me] + place.voterIds.filter { $0 != me }
    }

    var targetDay: TripDay? { snapshot?.day(target?.dayId) }

    /// Day sheet hint: timed items keep their time ("…_mixed"), otherwise all go to "Chưa xếp giờ".
    var dayPickerHint: String {
        let timed = allPending.contains { selected.contains($0.id) && $0.startMinute != nil }
        return timed ? tr("wsh_pick_day_hint_mixed") : tr("wsh_pick_day_hint", ["n": String(selected.count)])
    }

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
    case openVoters(PlaceID)
    case closeVoters
    case toggleScheduled
    case confirmSelection
    case pickDay(DayID)
    case closeDayPicker
    case setDates
    case dayPickerDismissed
    case tripEditClosed
}

enum WishlistUiEffect: Sendable {
    case navigate(ItineraryRoute)
    case openTripEdit(TripID)
    case close
    /// "Đã đưa n mục vào Ngày k" with "Xem" → that day.
    case moved(String, TripID, DayID)
    case snackbar(String)
}
