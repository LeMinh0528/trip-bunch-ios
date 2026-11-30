import CoreModel
import Database
import Foundation
import GRDB
import NetworkClient
import SettlementDomain
import Sync

// MARK: Row (LOCAL_DATA_MODEL §12 `settlements`; columns = openapi JSON names)

struct SettlementRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "settlements"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var id, tripId: String
    var planRound: Int
    var fromMemberId, toMemberId: String
    /// Base currency minor units.
    var amount: Int64
    var status: String
    var paidAt, cancelledAt: Date?
    var version: Int

    init(_ s: Components.Schemas.Settlement) {
        id = s.id
        tripId = s.tripId
        planRound = s.planRound
        fromMemberId = s.fromMemberId
        toMemberId = s.toMemberId
        amount = s.amount
        status = s.status.rawValue
        paidAt = s.paidAt
        cancelledAt = s.cancelledAt
        version = s.version
    }

    var domain: Settlement {
        Settlement(
            id: SettlementID(id), tripId: TripID(tripId), planRound: planRound, from: MemberID(fromMemberId),
            to: MemberID(toMemberId), amount: amount, status: Settlement.Status(rawValue: status) ?? .pending, paidAt: paidAt
        )
    }
}

enum SettlementLocal {
    /// Version rule of LOCAL_DATA_MODEL §2; `force`: snapshot or the response to my own write.
    static func save(_ s: Components.Schemas.Settlement, force: Bool, db: GRDB.Database) throws {
        if !force, let old = try SettlementRow.fetchOne(db, key: s.id), s.version <= old.version { return }
        try SettlementRow(s).save(db)
    }

    static func clear(_ tripId: String, db: GRDB.Database) throws {
        try SettlementRow.filter(sql: "trip_id = ?", arguments: [tripId]).deleteAll(db)
    }
}

// MARK: Sync handler (change entity `settlements`; no outbox: mark-paid needs the network, FR-SET-20)

struct SettlementSyncHandler: SyncHandler {
    let changeEntities: Set<Components.Schemas.ChangeEntity> = [.settlements]
    let mutationEntities: Set<SyncEntity> = []

    func apply(_ change: Components.Schemas.ChangeItem, tripId: String, snapshot: Bool, db: GRDB.Database) throws {
        switch (change.op, change.data) {
        case (.delete, _): try SettlementRow.deleteOne(db, key: change.id)
        case (.upsert, .Settlement(let settlement)?): try SettlementLocal.save(settlement, force: snapshot, db: db)
        default: break // another shape: the next snapshot repairs it
        }
    }

    func clear(tripId: String, db: GRDB.Database) throws { try SettlementLocal.clear(tripId, db: db) }

    func send(_ mutation: PendingMutation, api: APIClient) async throws -> @Sendable (GRDB.Database) throws -> Void {
        { _ in } // never enqueued (mutationEntities is empty)
    }

    func reload(_ mutation: PendingMutation, api: APIClient, database: AppDatabase) async {}
}

// MARK: Repository

/// Settlement plans: GRDB is the source of truth (offline read), filled by delta pull (`SettlementSyncHandler`).
/// Balances are computed on the device from local expenses + settlements (`ObserveBalancesUseCase`, MOBILE §2.2).
/// "Đã chuyển" / undo are online-only (FR-SET-20, FR-SET-22): API call, then the 2xx row into GRDB.
actor SettlementStore: SettlementRepository {
    private let api: APIClient
    private let database: AppDatabase
    private let sync: SyncEngine

    init(api: APIClient, database: AppDatabase, sync: SyncEngine) {
        self.api = api
        self.database = database
        self.sync = sync
    }

    nonisolated func observeSettlements(_ tripId: TripID) -> AsyncStream<[Settlement]> {
        database.observe { db in
            try SettlementRow.filter(sql: "trip_id = ?", arguments: [tripId.rawValue]).order(sql: "plan_round, id").fetchAll(db)
        }
        .mapStream { $0.map(\.domain) }
        .removeDuplicates()
    }

    func markPaid(_ settlement: Settlement) async throws { try await mark(settlement, paid: true) }
    func unmarkPaid(_ settlement: Settlement) async throws { try await mark(settlement, paid: false) }

    private func mark(_ settlement: Settlement, paid: Bool) async throws {
        let id = try await serverId(of: settlement)
        let row = try await api.call { client -> Components.Schemas.Settlement in
            if paid { return try await client.markSettlementPaid(path: .init(settlementId: id)).ok.body.json }
            return try await client.unmarkSettlementPaid(path: .init(settlementId: id)).ok.body.json
        }
        try await database.writer.write { try SettlementLocal.save(row, force: true, db: $0) }
        // The last payment settles the trip in the same server transaction (FR-SET-26): pull the trip now.
        await sync.pull(settlement.tripId.rawValue)
    }

    /// The row on screen may still be the provisional one computed on the device (plan not synced yet): load the
    /// official plan and use its pending row with the same payer and receiver.
    private func serverId(of settlement: Settlement) async throws -> String {
        let id = settlement.id.rawValue
        if try await database.writer.read({ try SettlementRow.exists($0, key: id) }) { return id }
        let tripId = settlement.tripId.rawValue
        let plan = try await api.call {
            try await $0.getSettlementPlan(path: .init(tripId: tripId), query: .init(preview: false)).ok.body.json
        }
        try await database.writer.write { db in
            for item in plan.items { try SettlementLocal.save(item, force: true, db: db) }
        }
        guard let row = plan.items.first(where: {
            $0.fromMemberId == settlement.from.rawValue && $0.toMemberId == settlement.to.rawValue && $0.status != .cancelled
        }) else { throw AppError(.invalidTransition) }
        return row.id
    }
}

package func makeSettlementSyncHandler() -> any SyncHandler { SettlementSyncHandler() }

package func makeSettlementRepository(api: APIClient, database: AppDatabase, sync: SyncEngine) -> any SettlementRepository {
    SettlementStore(api: api, database: database, sync: sync)
}
