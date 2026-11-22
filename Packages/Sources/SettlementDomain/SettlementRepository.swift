import CoreModel

/// Settlement plan rows (online-only writes).
public protocol SettlementRepository: Sendable {
    func observeSettlements(_ tripId: TripID) -> AsyncStream<[Settlement]>
    /// Marks the row paid ("Đã chuyển"). The row may still be a computed one when the server plan has not arrived;
    /// the whole value is passed so an implementation can upsert it.
    func markPaid(_ settlement: Settlement) async throws
    func unmarkPaid(_ settlement: Settlement) async throws
}
