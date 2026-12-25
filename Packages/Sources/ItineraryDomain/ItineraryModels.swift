import CoreModel
import Foundation
import TripDomain

public struct TripDay: Identifiable, Sendable, Equatable {
    public let id: DayID
    public let tripId: TripID
    public let date: LocalDate
    /// 1-based "Ngày n".
    public let index: Int
    /// Days have no title (API and schema dropped it); "Ngày n" is derived from `index`.
    public var note: String?

    public init(id: DayID, tripId: TripID, date: LocalDate, index: Int, note: String? = nil) {
        self.id = id
        self.tripId = tripId
        self.date = date
        self.index = index
        self.note = note
    }
}

/// One line of "Chi phí dự kiến" (FR-MAP-20).
public struct EstimatedCost: Sendable, Equatable, Hashable {
    public var label: String?
    public var amount: Money
    public var type: CostType

    public init(label: String?, amount: Money, type: CostType) {
        self.label = label
        self.amount = amount
        self.type = type
    }
}

/// A spot on the map (WGS84 degrees): geocoded from the address on the device, or a dropped pin (SCR-038).
public struct GeoPoint: Sendable, Equatable, Hashable {
    public var lat: Double
    public var lng: Double
    /// A hand-placed pin (API `location.manual`): later address edits no longer re-geocode it (SCR-007).
    public var manual: Bool

    public init(lat: Double, lng: Double, manual: Bool = false) {
        self.lat = lat
        self.lng = lng
        self.manual = manual
    }
}

/// A place in a day, a Wishlist item (`dayId == nil`) or a budget item (`kind == .budgetItem`).
public struct Place: Identifiable, Sendable, Equatable {
    public let id: PlaceID
    public let tripId: TripID
    public var dayId: DayID?
    /// ponytail: integer order inside its day/wishlist; switch to fractional index strings with the real sync.
    public var position: Int
    public var name: String
    public var note: String?
    public var url: URL?
    public var category: ExpenseCategory
    public var address: String?
    /// nil ⇒ not on the trip map yet ("Chưa có vị trí").
    public var location: GeoPoint?
    public var kind: PlaceKind
    /// Minutes after midnight (trip timezone); nil ⇒ "Chưa xếp giờ".
    public var startMinute: Int?
    public var durationMinutes: Int?
    public var estimatedCosts: [EstimatedCost]
    public var fromWishlist: Bool
    public var createdBy: MemberID
    public var createdAt: Date
    public var voterIds: [MemberID]
    public var syncStatus: SyncStatus
    public var version: Int

    public init(
        id: PlaceID, tripId: TripID, dayId: DayID?, position: Int, name: String, note: String? = nil, url: URL? = nil,
        category: ExpenseCategory = .food, address: String? = nil, location: GeoPoint? = nil, kind: PlaceKind = .place,
        startMinute: Int? = nil, durationMinutes: Int? = nil, estimatedCosts: [EstimatedCost] = [], fromWishlist: Bool = false,
        createdBy: MemberID, createdAt: Date, voterIds: [MemberID] = [], syncStatus: SyncStatus = .synced, version: Int = 1
    ) {
        self.id = id
        self.tripId = tripId
        self.dayId = dayId
        self.position = position
        self.name = name
        self.note = note
        self.url = url
        self.category = category
        self.address = address
        self.location = location
        self.kind = kind
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.estimatedCosts = estimatedCosts
        self.fromWishlist = fromWishlist
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.voterIds = voterIds
        self.syncStatus = syncStatus
        self.version = version
    }

    /// A budget item without a day (trip dates removed) is not in the Wishlist.
    public var isWishlist: Bool { dayId == nil && kind == .place }
    public var endMinute: Int? { startMinute.map { $0 + (durationMinutes ?? 0) } }
}

/// Form payload of SCR-007 / SCR-006 edit.
public struct PlaceDraft: Sendable, Equatable {
    public var kind: PlaceKind
    public var name: String
    public var note: String
    public var urlText: String
    public var category: ExpenseCategory
    public var address: String
    public var location: GeoPoint?
    /// The address could not be looked up (offline): find its pin once the network is back (SCR-007, local only).
    public var locateLater: Bool
    /// nil ⇒ Wishlist.
    public var dayId: DayID?
    public var startMinute: Int?
    public var durationMinutes: Int?
    public var estimatedCosts: [EstimatedCost]

    public init(
        kind: PlaceKind = .place, name: String = "", note: String = "", urlText: String = "",
        category: ExpenseCategory = .food, address: String = "", location: GeoPoint? = nil, locateLater: Bool = false,
        dayId: DayID? = nil, startMinute: Int? = nil, durationMinutes: Int? = nil, estimatedCosts: [EstimatedCost] = []
    ) {
        self.kind = kind
        self.name = name
        self.note = note
        self.urlText = urlText
        self.category = category
        self.address = address
        self.location = location
        self.locateLater = locateLater
        self.dayId = dayId
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.estimatedCosts = estimatedCosts
    }

    public init(editing place: Place) {
        self.init(
            kind: place.kind, name: place.name, note: place.note ?? "", urlText: place.url?.absoluteString ?? "",
            category: place.category, address: place.address ?? "", location: place.location, dayId: place.dayId,
            startMinute: place.startMinute,
            durationMinutes: place.durationMinutes, estimatedCosts: place.estimatedCosts
        )
    }
}

/// BR-MAP-01 + role (Domain Requirements §2.3) for the itinerary of one trip.
public struct ItineraryPermissions: Sendable, Equatable {
    /// Owner, not locked: days, timed places, order, budget items.
    public let canEditItinerary: Bool
    /// Settling: only notes.
    public let canEditNotesOnly: Bool
    /// Any active member while the itinerary is not locked and the trip is not settling.
    public let canAddToWishlist: Bool
    public let canVote: Bool
    /// Owner moves Wishlist items into days.
    public let canSchedule: Bool

    public init(isOwner: Bool, status: TripStatus, isArchived: Bool) {
        let locked = isArchived || status == .settled
        let settling = status == .settling
        canEditItinerary = isOwner && !locked && !settling
        canEditNotesOnly = !locked && settling
        canAddToWishlist = !locked && !settling
        canVote = !locked && !settling
        canSchedule = isOwner && !locked && !settling
    }

    public init(trip: Trip) { self.init(isOwner: trip.isOwner, status: trip.status, isArchived: trip.isArchived) }

    /// Participants may edit / delete their own Wishlist items (FR-MAP-08).
    public func canEdit(_ place: Place, me: MemberID) -> Bool {
        if canEditItinerary { return true }
        return place.isWishlist && place.createdBy == me && canAddToWishlist
    }
}
