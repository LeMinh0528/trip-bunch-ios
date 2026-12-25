import CoreModel
import Foundation
import TripDomain

/// Everything SCR-005 renders, recomputed whenever trip, members, rates, days or places change.
public struct ItineraryOverview: Sendable, Equatable {
    public struct DayPlan: Sendable, Equatable, Identifiable {
        public let day: TripDay
        public let timeline: DayTimeline
        public let budgetBase: Int64
        public let isToday: Bool
        public var id: DayID { day.id }
    }

    public let trip: Trip
    public let days: [DayPlan]
    public let wishlist: [Place]
    public let budget: PlannedBudget
    public let permissions: ItineraryPermissions
    /// "+ Thêm ngày": no end date and Owner (FR-MAP-01).
    public let canAddDay: Bool
    public let activeMemberCount: Int
    /// Every place of the trip incl. budget items and the Wishlist, the members and the fx rates the plan used.
    public let places: [Place]
    public let members: [TripMember]
    public let rates: [FxRate]
}

public struct ObserveItineraryUseCase: Sendable {
    private let trips: any TripRepository
    private let members: any MembersRepository
    private let itinerary: any ItineraryRepository

    public init(trips: any TripRepository, members: any MembersRepository, itinerary: any ItineraryRepository) {
        self.trips = trips
        self.members = members
        self.itinerary = itinerary
    }

    public func callAsFunction(_ tripId: TripID, now: @escaping @Sendable () -> Date = { Date() }) -> AsyncStream<ItineraryOverview?> {
        let tripAndMembers = combineLatest(trips.observeTrip(tripId), members.observeMembers(tripId))
        let plan = combineLatest(trips.observeFxRates(tripId), itinerary.observeDays(tripId), itinerary.observePlaces(tripId))
        return combineLatest(tripAndMembers, plan).mapStream { first, second in
            guard let trip = first.0 else { return nil }
            return Self.build(trip: trip, members: first.1, rates: second.0, days: second.1, places: second.2, now: now())
        }
    }

    public static func build(
        trip: Trip, members: [TripMember], rates: [FxRate], days: [TripDay], places: [Place], now: Date
    ) -> ItineraryOverview {
        let active = members.filter(\.isActive).count
        let today = trip.today(now: now)
        let isOngoing = trip.status == .ongoing || trip.phase(now: now) == .ongoing
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = trip.timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let nowMinute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let budget = BudgetCalculator.plan(days: days, places: places, base: trip.baseCurrency, rates: rates, activeMembers: active)
        let plans = days.sorted { $0.index < $1.index }.map { day in
            let isToday = day.date == today
            return ItineraryOverview.DayPlan(
                day: day,
                timeline: TimelineLayout.layout(
                    places.filter { $0.dayId == day.id }, nowMinute: isOngoing && isToday ? nowMinute : nil
                ),
                budgetBase: budget.total(for: day.id),
                isToday: isToday
            )
        }
        let permissions = ItineraryPermissions(trip: trip)
        return ItineraryOverview(
            trip: trip,
            days: plans,
            wishlist: places.filter(\.isWishlist),
            budget: budget,
            permissions: permissions,
            canAddDay: permissions.canEditItinerary && trip.endDate == nil && trip.startDate != nil,
            activeMemberCount: active,
            places: places, members: members, rates: rates
        )
    }
}

/// Planned budget only (SCR-010 card and "Khoản dự kiến" sheet).
public struct ObservePlannedBudgetUseCase: Sendable {
    private let trips: any TripRepository
    private let members: any MembersRepository
    private let itinerary: any ItineraryRepository

    public init(trips: any TripRepository, members: any MembersRepository, itinerary: any ItineraryRepository) {
        self.trips = trips
        self.members = members
        self.itinerary = itinerary
    }

    public func callAsFunction(_ tripId: TripID) -> AsyncStream<PlannedBudget?> {
        let tripAndMembers = combineLatest(trips.observeTrip(tripId), members.observeMembers(tripId))
        let plan = combineLatest(trips.observeFxRates(tripId), itinerary.observeDays(tripId), itinerary.observePlaces(tripId))
        return combineLatest(tripAndMembers, plan).mapStream { first, second in
            guard let trip = first.0 else { return nil }
            return BudgetCalculator.plan(
                days: second.1, places: second.2, base: trip.baseCurrency, rates: second.0,
                activeMembers: first.1.filter(\.isActive).count
            )
        }
    }
}

public enum PlaceRules {
    public enum DraftError: Error, Equatable, Sendable {
        case nameLength, noteLength, urlInvalid, addressLength, durationInvalid, costLineInvalid(index: Int)
        case tooManyCosts, budgetItemNeedsOneAmount
    }

    /// SCR-007 §2 validation.
    public static func validate(_ draft: PlaceDraft) -> [DraftError] {
        var errors: [DraftError] = []
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !(1...200).contains(name.count) { errors.append(.nameLength) }
        if draft.kind == .budgetItem {
            if draft.estimatedCosts.count != 1 || (draft.estimatedCosts.first?.amount.amount ?? 0) <= 0 {
                errors.append(.budgetItemNeedsOneAmount)
            }
            return errors
        }
        if draft.note.count > 2000 { errors.append(.noteLength) }
        let url = draft.urlText.trimmingCharacters(in: .whitespaces)
        if !url.isEmpty && (url.count > 2000 || !(url.lowercased().hasPrefix("http://") || url.lowercased().hasPrefix("https://"))) {
            errors.append(.urlInvalid)
        }
        if draft.address.count > 200 { errors.append(.addressLength) }
        if let duration = draft.durationMinutes, !(15...1440).contains(duration) || duration % 15 != 0 {
            errors.append(.durationInvalid)
        }
        if draft.estimatedCosts.count > 20 { errors.append(.tooManyCosts) }
        for (index, cost) in draft.estimatedCosts.enumerated() {
            let label = cost.label?.trimmingCharacters(in: .whitespaces) ?? ""
            if !(1...100).contains(label.count) || cost.amount.amount <= 0 { errors.append(.costLineInvalid(index: index)) }
        }
        return errors
    }
}

public struct SavePlaceUseCase: Sendable {
    private let itinerary: any ItineraryRepository
    public init(itinerary: any ItineraryRepository) { self.itinerary = itinerary }

    public func callAsFunction(
        trip: Trip, editing place: Place?, draft: PlaceDraft
    ) async throws -> Place {
        let permissions = ItineraryPermissions(trip: trip)
        if let place {
            guard permissions.canEdit(place, me: trip.myMemberId) else { throw AppError(.forbidden) }
        } else if draft.dayId != nil || draft.kind == .budgetItem {
            guard permissions.canEditItinerary else { throw AppError(.forbidden) }
        } else {
            guard permissions.canAddToWishlist else { throw AppError(.tripLocked) }
        }
        guard PlaceRules.validate(draft).isEmpty else { throw AppError(.validation) }
        var clean = draft
        clean.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.kind == .budgetItem { clean.category = .other }
        return try await itinerary.savePlace(trip.id, id: place?.id, draft: clean, createdBy: place?.createdBy ?? trip.myMemberId)
    }
}

public struct DeletePlaceUseCase: Sendable {
    private let itinerary: any ItineraryRepository
    public init(itinerary: any ItineraryRepository) { self.itinerary = itinerary }
    public func callAsFunction(trip: Trip, place: Place) async throws {
        let permissions = ItineraryPermissions(trip: trip)
        guard permissions.canEdit(place, me: trip.myMemberId) else { throw AppError(.forbidden) }
        try await itinerary.deletePlace(place.id)
    }
}

/// "Đặt giờ…", "Bỏ giờ", "Chuyển sang ngày…", "Về Wishlist" (Owner).
public struct MovePlaceUseCase: Sendable {
    private let itinerary: any ItineraryRepository
    public init(itinerary: any ItineraryRepository) { self.itinerary = itinerary }
    public func callAsFunction(trip: Trip, place: PlaceID, to dayId: DayID?, startMinute: Int?) async throws {
        guard ItineraryPermissions(trip: trip).canEditItinerary
        else { throw AppError(.forbidden) }
        if let startMinute, !(0..<1440).contains(startMinute) { throw AppError(.validation) }
        // Wishlist items may keep a planned start time (kept when they move into a day).
        try await itinerary.movePlace(place, to: dayId, startMinute: startMinute)
    }
}

public struct ScheduleWishlistItemsUseCase: Sendable {
    private let itinerary: any ItineraryRepository
    public init(itinerary: any ItineraryRepository) { self.itinerary = itinerary }
    public func callAsFunction(trip: Trip, places: [PlaceID], to dayId: DayID) async throws {
        guard ItineraryPermissions(trip: trip).canSchedule
        else { throw AppError(.forbidden) }
        guard !places.isEmpty else { return }
        try await itinerary.schedule(places, to: dayId)
    }
}

/// "Đặt ghim" on the trip map (SCR-038): same edit rule as the place form.
public struct SetPlaceLocationUseCase: Sendable {
    private let itinerary: any ItineraryRepository
    public init(itinerary: any ItineraryRepository) { self.itinerary = itinerary }
    public func callAsFunction(trip: Trip, place: Place, location: GeoPoint?) async throws {
        guard ItineraryPermissions(trip: trip).canEdit(place, me: trip.myMemberId) else { throw AppError(.forbidden) }
        try await itinerary.setLocation(place.id, location)
    }
}

public struct TogglePlaceVoteUseCase: Sendable {
    private let itinerary: any ItineraryRepository
    public init(itinerary: any ItineraryRepository) { self.itinerary = itinerary }
    public func callAsFunction(trip: Trip, place: Place, me: TripMember) async throws {
        guard place.isWishlist, !me.isPlaceholder,
              ItineraryPermissions(trip: trip).canVote
        else { throw AppError(.forbidden) }
        try await itinerary.setVote(place.id, member: me.id, isOn: !place.voterIds.contains(me.id))
    }
}

public struct AddTripDayUseCase: Sendable {
    private let itinerary: any ItineraryRepository
    public init(itinerary: any ItineraryRepository) { self.itinerary = itinerary }
    public func callAsFunction(trip: Trip) async throws {
        guard trip.endDate == nil,
              ItineraryPermissions(trip: trip).canEditItinerary
        else { throw AppError(.forbidden) }
        try await itinerary.addDay(trip.id)
    }
}
