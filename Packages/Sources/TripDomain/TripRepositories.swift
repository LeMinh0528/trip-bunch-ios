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
    func deleteTrip(_ id: TripID) async throws
    func leaveTrip(_ id: TripID) async throws
    func transferOwner(_ id: TripID, to member: MemberID) async throws
    func observeFxRates(_ id: TripID) -> AsyncStream<[FxRate]>
    func setFxRate(_ id: TripID, currency: CurrencyCode, rate: DecimalNumber) async throws
    func fetchJoinLink(_ id: TripID) async throws -> URL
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
