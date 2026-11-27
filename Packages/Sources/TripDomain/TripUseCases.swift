import CoreModel
import Foundation

/// Home lists (FR-TRIP-04, FR-TRIP-18).
public struct TripList: Sendable, Equatable {
    public let ongoing: [Trip]
    public let upcoming: [Trip]
    public let past: [Trip]
    /// Includes archived trips, newest favourite first.
    public let favorites: [Trip]
    /// Newest archive first.
    public let archived: [Trip]

    public var hasAnyTrip: Bool { !ongoing.isEmpty || !upcoming.isEmpty || !past.isEmpty || !archived.isEmpty }
}

public struct ObserveTripListUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }

    public func callAsFunction(now: @escaping @Sendable () -> Date = { Date() }) -> AsyncStream<TripList> {
        trips.observeTrips().mapStream { Self.group($0, now: now()) }
    }

    public static func group(_ all: [Trip], now: Date) -> TripList {
        let active = all.filter { !$0.isArchived }
        func phase(_ p: TripPhase) -> [Trip] { active.filter { $0.phase(now: now) == p } }
        let byStart: (Trip, Trip) -> Bool = { ($0.startDate ?? .init(year: 9999, month: 1, day: 1)) < ($1.startDate ?? .init(year: 9999, month: 1, day: 1)) }
        return TripList(
            ongoing: phase(.ongoing).sorted(by: byStart),
            // Trips without dates go last in "Sắp tới".
            upcoming: phase(.upcoming).sorted(by: byStart),
            past: phase(.past).sorted { ($0.endDate ?? $0.startDate ?? .init(year: 0, month: 1, day: 1)) > ($1.endDate ?? $1.startDate ?? .init(year: 0, month: 1, day: 1)) },
            favorites: all.filter(\.isFavorite).sorted { ($0.favoritedAt ?? .distantPast) > ($1.favoritedAt ?? .distantPast) },
            archived: all.filter(\.isArchived).sorted { ($0.archivedAt ?? .distantPast) > ($1.archivedAt ?? .distantPast) }
        )
    }
}

extension Trip {
    /// Calendar band (FR-TRIP-13): start…end; no end → until today while ongoing, else start only. nil without dates.
    public func calendarRange(now: Date = Date()) -> ClosedRange<LocalDate>? {
        guard let start = startDate else { return nil }
        if let end = endDate { return start...max(start, end) }
        if status == .ongoing { return start...max(start, today(now: now)) }
        return start...start
    }

    /// Days until start in the trip timezone (calendar "Còn {n} ngày"); nil once started.
    public func daysUntilStart(now: Date = Date()) -> Int? {
        guard let start = startDate else { return nil }
        let days = today(now: now).days(until: start)
        return days > 0 ? days : nil
    }
}

public struct CreateTripUseCase: Sendable {
    private let trips: any TripRepository
    private let days: any TripDaysRepository
    public init(trips: any TripRepository, days: any TripDaysRepository) {
        self.trips = trips
        self.days = days
    }

    public func callAsFunction(_ draft: TripDraft, ownerName: String) async throws -> Trip {
        guard TripRules.validate(draft, ownerName: ownerName).isEmpty else { throw AppError(.validation) }
        let trip = try await trips.createTrip(draft)
        // TODO(api): createTrip creates the days server-side.
        _ = try await days.applyDates(trip.id, start: draft.startDate, end: draft.endDate)
        return trip
    }
}

public struct UpdateTripUseCase: Sendable {
    private let trips: any TripRepository
    private let days: any TripDaysRepository
    public init(trips: any TripRepository, days: any TripDaysRepository) {
        self.trips = trips
        self.days = days
    }

    /// Returns the names of places moved to the Wishlist.
    public func callAsFunction(_ id: TripID, _ draft: TripDraft) async throws -> [String] {
        var editable = draft
        editable.placeholderNames = []
        guard TripRules.validate(editable, ownerName: nil).isEmpty else { throw AppError(.validation) }
        let moved = try await trips.updateTrip(id, editable)
        // TODO(api): updateTrip re-dates the days server-side and lists the moved places; drop this call then.
        return try await moved + days.applyDates(id, start: editable.startDate, end: editable.endDate)
    }

    /// What saving new dates would drop (SCR-004 "Chuyến đi còn n ngày" / "Bỏ ngày của chuyến đi?").
    public struct Shrink: Sendable, Equatable {
        /// Day count after the change; 0 when the dates are removed.
        public let dayCount: Int
        public let droppedDays: Int
        public let movingPlaces: Int

        public init(dayCount: Int, droppedDays: Int, movingPlaces: Int) {
            self.dayCount = dayCount
            self.droppedDays = droppedDays
            self.movingPlaces = movingPlaces
        }
    }

    /// nil when no place would move to the Wishlist (longer, same length, or only empty days dropped).
    public func shrink(_ id: TripID, start: LocalDate?, end: LocalDate?) async -> Shrink? {
        let counts = await days.placeCountsByDay(id)
        let count = TripRules.dayCount(start: start, end: end, current: counts.count)
        let moving = counts.dropFirst(count).reduce(0, +)
        return moving > 0 ? Shrink(dayCount: count, droppedDays: counts.count - count, movingPlaces: moving) : nil
    }
}

public struct ToggleFavoriteUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }
    public func callAsFunction(_ id: TripID, isFavorite: Bool) async throws {
        try await trips.setFavorite(id, isFavorite: isFavorite)
    }
}

/// Start / end / reopen (Owner, online). Allowed transitions per Domain Requirements §2.2.
public struct ChangeTripStatusUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }

    public static func available(for trip: Trip) -> [TripTransition] {
        guard trip.isOwner, !trip.isArchived else { return [] }
        switch trip.status {
        case .planning: return [.start, .end]
        case .ongoing: return [.end]
        case .settling, .settled: return [.reopen]
        }
    }

    public func callAsFunction(_ trip: Trip, _ transition: TripTransition) async throws {
        guard Self.available(for: trip).contains(transition) else { throw AppError(.invalidTransition) }
        try await trips.transition(trip.id, transition)
    }
}

public struct SetTripArchivedUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }
    public func callAsFunction(_ id: TripID, archived: Bool) async throws {
        try await trips.setArchived(id, archived: archived)
    }
}

/// Permanent delete; the user must type the exact trip title (SCR-022).
public struct DeleteTripUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }

    public static func confirmMatches(_ typed: String, title: String) -> Bool {
        typed.trimmingCharacters(in: .whitespaces) == title.trimmingCharacters(in: .whitespaces)
    }

    public func callAsFunction(_ trip: Trip, typedTitle: String) async throws {
        guard Self.confirmMatches(typedTitle, title: trip.title) else { throw AppError(.validation) }
        try await trips.deleteTrip(trip.id)
    }
}

public struct LeaveTripUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }
    public func callAsFunction(_ trip: Trip) async throws {
        // The owner has to hand over ownership first (tse_leave_owner_first).
        guard !trip.isOwner else { throw AppError(.forbidden) }
        try await trips.leaveTrip(trip.id)
    }
}

public struct TransferOwnerUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }
    public func callAsFunction(_ id: TripID, to member: TripMember) async throws {
        guard !member.isPlaceholder, member.isActive else { throw AppError(.validation) }
        try await trips.transferOwner(id, to: member.id)
    }
}

public struct SetFxRateUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }
    public func callAsFunction(_ id: TripID, currency: CurrencyCode, rateText: String) async throws {
        guard let rate = DecimalNumber(string: rateText), rate.isPositive else { throw AppError(.validation) }
        try await trips.setFxRate(id, currency: currency, rate: rate)
    }
}

public struct GetJoinLinkUseCase: Sendable {
    private let trips: any TripRepository
    public init(trips: any TripRepository) { self.trips = trips }
    public func callAsFunction(_ id: TripID) async throws -> URL { try await trips.fetchJoinLink(id) }
}
