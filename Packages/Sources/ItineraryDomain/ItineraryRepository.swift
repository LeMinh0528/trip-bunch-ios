import CoreModel

/// Days and places of a trip. Place, order and votes are offline-capable (outbox); days are online-only.
public protocol ItineraryRepository: Sendable {
    func observeDays(_ tripId: TripID) -> AsyncStream<[TripDay]>
    /// Every place of the trip (days, Wishlist, budget items), not deleted.
    func observePlaces(_ tripId: TripID) -> AsyncStream<[Place]>
    /// Create when `id` is nil.
    func savePlace(_ tripId: TripID, id: PlaceID?, draft: PlaceDraft, createdBy: MemberID) async throws -> Place
    func deletePlace(_ id: PlaceID) async throws
    /// Move to a day (nil = back to Wishlist) and/or set the start time (nil = "Chưa xếp giờ").
    func movePlace(_ id: PlaceID, to dayId: DayID?, startMinute: Int?) async throws
    /// Bulk Wishlist → day, one transaction: timed items keep their start time, the rest go to "Chưa xếp giờ".
    func schedule(_ ids: [PlaceID], to dayId: DayID) async throws
    /// A dropped pin on the trip map (nil clears it); one offline PATCH field `location`.
    func setLocation(_ id: PlaceID, _ location: GeoPoint?) async throws
    func setVote(_ id: PlaceID, member: MemberID, isOn: Bool) async throws
    func addDay(_ tripId: TripID) async throws
    /// Looks up the pins of places saved offline with `PlaceDraft.locateLater`; run when the network is back.
    func locatePending() async
}
