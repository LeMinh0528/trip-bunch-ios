import CoreModel
import Foundation

/// Trips of the current user. Favourite is offline-capable (outbox); every other write is online-only.
public protocol TripRepository: Sendable {
    func observeTrips() -> AsyncStream<[Trip]>
    func observeTrip(_ id: TripID) -> AsyncStream<Trip?>
    func refresh() async throws
    func createTrip(_ draft: TripDraft) async throws -> Trip
    /// Returns names of places moved back to the Wishlist because they fell outside the new dates (FR-MAP-01).
    func updateTrip(_ id: TripID, _ draft: TripDraft) async throws -> [String]
    func setFavorite(_ id: TripID, isFavorite: Bool) async throws
    func transition(_ id: TripID, _ transition: TripTransition) async throws
    func setArchived(_ id: TripID, archived: Bool) async throws
    /// Owner only, online only (`PUT /trips/{id}/chat`, CHAT.md §6.1).
    func setChatEnabled(_ id: TripID, enabled: Bool) async throws
    func deleteTrip(_ id: TripID) async throws
    func leaveTrip(_ id: TripID) async throws
    func transferOwner(_ id: TripID, to member: MemberID) async throws
    func observeFxRates(_ id: TripID) -> AsyncStream<[FxRate]>
    func setFxRate(_ id: TripID, currency: CurrencyCode, rate: DecimalNumber) async throws
    func fetchJoinLink(_ id: TripID) async throws -> URL
}

/// Itinerary days of a trip as seen by a date change (FR-MAP-01): days follow their order, not the calendar date.
public protocol TripDaysRepository: Sendable {
    /// Places (kind = place, not budget items) on each day, in day order; empty when the trip has no days.
    func placeCountsByDay(_ tripId: TripID) async -> [Int]
    /// Day k keeps its places and gets date start + k - 1; extra days are appended empty; dropped trailing days send
    /// their places to the Wishlist (time, duration, costs kept) and their budget items to the last remaining day.
    /// No start ⇒ no days. Returns the names of the places moved to the Wishlist.
    func applyDates(_ tripId: TripID, start: LocalDate?, end: LocalDate?) async throws -> [String]
}

public protocol MembersRepository: Sendable {
    func observeMembers(_ tripId: TripID) -> AsyncStream<[TripMember]>
    /// Pending requests (Owner, online only); empty for participants.
    func observeJoinRequests(_ tripId: TripID) -> AsyncStream<[JoinRequest]>
    func refreshJoinRequests(_ tripId: TripID) async throws
    func addPlaceholder(_ tripId: TripID, name: String) async throws
    func setNickname(_ tripId: TripID, member: MemberID, nickname: String) async throws
    func removeMember(_ tripId: TripID, member: MemberID) async throws
    func unassign(_ tripId: TripID, member: MemberID) async throws
    func mergePlaceholder(_ tripId: TripID, placeholder: MemberID, into member: MemberID) async throws
    func approve(_ request: JoinRequestID) async throws
    func reject(_ request: JoinRequestID) async throws
}

/// Joining by link / QR (online only).
public protocol JoinRepository: Sendable {
    /// Throws `AppError(.gone)` when the link is no longer valid (410).
    func preview(token: String) async throws -> JoinPreview
    func sendRequest(token: String, claimMemberId: MemberID?, newDisplayName: String?) async throws -> JoinRequest
    func cancelRequest(_ id: JoinRequestID) async throws
}
