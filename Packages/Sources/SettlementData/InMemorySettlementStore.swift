import CoreModel
import Foundation
import SettlementDomain

/// In-memory settlement plans. Nha Trang is settling (PDS §7.1 plan, Huy already paid); Sapa is fully paid.
/// ponytail: placeholder until API + GRDB.
actor InMemorySettlementStore: SettlementRepository {
    private let settlements = Broadcast(InMemorySettlementStore.seed())

    nonisolated func observeSettlements(_ tripId: TripID) -> AsyncStream<[Settlement]> {
        // TODO(api): getSettlementPlan
        settlements.stream().mapStream { $0.filter { $0.tripId == tripId } }.removeDuplicates()
    }

    func markPaid(_ settlement: Settlement) async throws {
        // TODO(api): markSettlementPaid (online only)
        await simulatedLatency()
        upsert(settlement, status: .paid, paidAt: Date())
    }

    func unmarkPaid(_ settlement: Settlement) async throws {
        // TODO(api): unmarkSettlementPaid (online only)
        await simulatedLatency()
        upsert(settlement, status: .pending, paidAt: nil)
    }

    private func upsert(_ settlement: Settlement, status: Settlement.Status, paidAt: Date?) {
        settlements.update { list in
            var row = settlement
            row.status = status
            row.paidAt = paidAt
            if let index = list.firstIndex(where: { $0.id == settlement.id }) { list[index] = row } else { list.append(row) }
        }
    }

    private static func seed() -> [Settlement] {
        typealias NhaTrang = PlaceholderSeed.NhaTrang
        typealias Sapa = PlaceholderSeed.Sapa
        return [
            Settlement(id: SettlementID("set-nt-1"), tripId: NhaTrang.trip, planRound: 1, from: NhaTrang.trang,
                       to: NhaTrang.minh, amount: 1_300_000, status: .pending),
            Settlement(id: SettlementID("set-nt-2"), tripId: NhaTrang.trip, planRound: 1, from: NhaTrang.huy,
                       to: NhaTrang.minh, amount: 600_000, status: .paid, paidAt: PlaceholderSeed.instant(days: -3, hour: 10)),
            Settlement(id: SettlementID("set-nt-3"), tripId: NhaTrang.trip, planRound: 1, from: NhaTrang.lan,
                       to: NhaTrang.minh, amount: 600_000, status: .pending),
            Settlement(id: SettlementID("set-sapa-1"), tripId: Sapa.trip, planRound: 1, from: Sapa.minh,
                       to: Sapa.trang, amount: 600_000, status: .paid, paidAt: PlaceholderSeed.instant(days: -250, hour: 9)),
        ]
    }
}

public func makeSettlementRepository() -> any SettlementRepository { InMemorySettlementStore() }
