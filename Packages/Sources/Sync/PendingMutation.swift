import CoreModel
import Foundation
package import GRDB

/// One row of `pending_mutations` (LOCAL_DATA_MODEL §5.1). Written by a Data module in the same transaction as the
/// optimistic change of its own table (CODING_RULES §8.1), then sent by `SyncEngine`.
package struct PendingMutation: Codable, Sendable, Equatable, FetchableRecord, PersistableRecord {
    package static let databaseTableName = "pending_mutations"
    package static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    package static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    package var opId: String
    package var tripId: String
    /// `SyncEntity` raw value (see `kind`).
    package var entity: String
    package var entityId: String
    /// `SyncOperation` raw value.
    package var op: String
    /// JSON of the request body in openapi.yaml (update: changed fields only).
    package var payload: String
    package var baseVersion: Int?
    package var clientAt: Date
    /// `SyncItem.Status` raw value: queued / sending / rejected.
    package var status: String
    package var attempts: Int
    package var lastError: String?
    package var nextAttemptAt: Date?
    package var createdAt: Date
    /// Client-only column: what SCR-025 shows (expense title, place name, trip title).
    package var label: String

    /// Adds a mutation inside the caller's write transaction; call `SyncEngine.kick(tripId)` after the commit.
    package static func enqueue(
        _ db: GRDB.Database, tripId: String, entity: SyncEntity, entityId: String, op: SyncOperation,
        payload: [String: Any] = [:], baseVersion: Int? = nil, label: String, clientAt: Date = Date()
    ) throws {
        let json = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        try PendingMutation(
            opId: MutationID.make().rawValue, tripId: tripId, entity: entity.rawValue, entityId: entityId, op: op.rawValue,
            payload: String(decoding: json, as: UTF8.self), baseVersion: baseVersion, clientAt: clientAt, status: "queued",
            attempts: 0, lastError: nil, nextAttemptAt: nil, createdAt: Date(), label: label
        ).insert(db)
    }

    // Raw strings in the row (public enums cannot conform to GRDB protocols from a package import).
    package var kind: SyncEntity? { SyncEntity(rawValue: entity) }
    package var operation: SyncOperation { SyncOperation(rawValue: op) ?? .update }
    var state: SyncItem.Status { SyncItem.Status(rawValue: status) ?? .queued }

    package var payloadObject: [String: Any] {
        (try? JSONSerialization.jsonObject(with: Data(payload.utf8))) as? [String: Any] ?? [:]
    }

    /// Head of the queue of a trip: oldest row in **any** status (LOCAL_DATA_MODEL §12, last paragraph).
    static func head(_ db: GRDB.Database, tripId: String) throws -> PendingMutation? {
        try PendingMutation
            .filter(sql: "trip_id = ?", arguments: [tripId])
            .order(sql: "created_at, rowid")
            .fetchOne(db)
    }

    /// Whether an entity still has a mutation waiting (e.g. `trip_favorite`: pulled payloads must not undo it).
    package static func exists(_ db: GRDB.Database, entity: SyncEntity, entityId: String) throws -> Bool {
        try PendingMutation.filter(sql: "entity = ? AND entity_id = ?", arguments: [entity.rawValue, entityId]).fetchCount(db) > 0
    }
}
