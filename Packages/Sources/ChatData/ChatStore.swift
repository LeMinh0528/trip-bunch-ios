import ChatDomain
import CoreModel
import Database
import Foundation
import GRDB
import NetworkClient
import Sync

// MARK: Row (LOCAL_DATA_MODEL §12; columns = openapi JSON names)

struct ChatRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "chat_messages"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var id, tripId, senderMemberId, body: String
    /// 0 while the message waits in the outbox.
    var version: Int
    var createdAt: Date

    init(id: String, tripId: String, senderMemberId: String, body: String, version: Int, createdAt: Date) {
        self.id = id
        self.tripId = tripId
        self.senderMemberId = senderMemberId
        self.body = body
        self.version = version
        self.createdAt = createdAt
    }

    init(_ m: Components.Schemas.ChatMessage) {
        self.init(id: m.id, tripId: m.tripId, senderMemberId: m.senderMemberId, body: m.body, version: m.version, createdAt: m.createdAt)
    }

    func domain(_ state: EntitySyncState?) -> ChatMessage {
        ChatMessage(
            id: ChatMessageID(id), tripId: TripID(tripId), senderMemberId: MemberID(senderMemberId), body: body,
            createdAt: createdAt, syncStatus: state?.status ?? .synced
        )
    }

    /// A server message; `force` = my own 2xx response (same version included).
    static func save(_ m: Components.Schemas.ChatMessage, force: Bool, db: GRDB.Database) throws {
        if !force, let old = try ChatRow.fetchOne(db, key: m.id), m.version <= old.version { return }
        try ChatRow(m).save(db)
    }
}

// MARK: Sync handler (change entity `chat_messages`, outbox entity `chat_message`)

struct ChatSyncHandler: SyncHandler {
    let changeEntities: Set<Components.Schemas.ChangeEntity> = [.chatMessages]
    let mutationEntities: Set<SyncEntity> = [.chatMessage]

    func apply(_ change: Components.Schemas.ChangeItem, tripId: String, snapshot: Bool, db: GRDB.Database) throws {
        switch (change.op, change.data) {
        case (.delete, _): try ChatRow.deleteOne(db, key: change.id)
        case (.upsert, .ChatMessage(let message)?): try ChatRow.save(message, force: snapshot, db: db)
        default: break
        }
    }

    /// No-op: a full snapshot carries no chat (it is paged through `/messages`), so the cache stays. Rows go with their
    /// trip row or when it is archived (triggers of migration `v5_chat`).
    func clear(tripId: String, db: GRDB.Database) throws {}

    func send(_ mutation: PendingMutation, api: APIClient) async throws -> @Sendable (GRDB.Database) throws -> Void {
        let payload = mutation.payloadObject
        let body = Components.Schemas.MessageCreate(id: mutation.entityId, body: payload["body"] as? String ?? "")
        let tripId = mutation.tripId
        let clientAt = mutation.clientAt
        let message = try await api.call { client -> Components.Schemas.ChatMessage in
            let output = try await client.sendMessage(path: .init(tripId: tripId), headers: .init(xClientAt: clientAt), body: .json(body))
            if case .created(let created) = output { return try created.body.json }
            return try output.ok.body.json // same id sent again (R10)
        }
        return { try ChatRow.save(message, force: true, db: $0) }
    }

    /// "Huỷ" at SCR-025 (SYN-06): the message leaves the device; nothing to fetch.
    func reload(_ mutation: PendingMutation, api: APIClient, database: AppDatabase) async {
        _ = try? await database.writer.write { try ChatRow.deleteOne($0, key: mutation.entityId) }
    }
}

// MARK: Repository

actor ChatStore: ChatRepository {
    private let api: APIClient
    private let database: AppDatabase
    private let sync: SyncEngine

    init(api: APIClient, database: AppDatabase, sync: SyncEngine) {
        self.api = api
        self.database = database
        self.sync = sync
    }

    // ponytail: observes every local message of the trip; window it if rooms get to many thousands.
    nonisolated func observeMessages(_ tripId: TripID) -> AsyncStream<[ChatMessage]> {
        let rows = database.observe { db in
            try ChatRow.filter(sql: "trip_id = ?", arguments: [tripId.rawValue]).order(sql: "created_at, id").fetchAll(db)
        }
        return combineLatest(rows, sync.observeEntityStatuses()).mapStream { rows, states in
            let messages = rows.map { $0.domain(states[$0.id]) }
            return messages.filter { $0.syncStatus == .synced } + messages.filter { $0.syncStatus != .synced }
        }.removeDuplicates()
    }

    func loadPage(_ tripId: TripID, cursor: String?) async throws -> String? {
        let page = try await api.call {
            try await $0.listMessages(path: .init(tripId: tripId.rawValue), query: .init(cursor: cursor, limit: 50)).ok.body.json
        }
        try await database.writer.write { db in
            for message in page.items { try ChatRow.save(message, force: false, db: db) }
        }
        return page.hasMore == true ? page.nextCursor : nil
    }

    func send(_ tripId: TripID, body: String) async throws {
        do {
            try await database.writer.write { db in
                guard let me = try String.fetchOne(db, sql: "SELECT my_member_id FROM trips WHERE id = ?", arguments: [tripId.rawValue]) else {
                    throw AppError(.notFound)
                }
                let id = ChatMessageID.make().rawValue
                try ChatRow(id: id, tripId: tripId.rawValue, senderMemberId: me, body: body, version: 0, createdAt: Date()).insert(db)
                try PendingMutation.enqueue(
                    db, tripId: tripId.rawValue, entity: .chatMessage, entityId: id, op: .create,
                    payload: ["id": id, "body": body], label: String(body.prefix(80))
                )
            }
        } catch {
            throw AppError(.localWriteFailed)
        }
        sync.kick(tripId.rawValue)
    }

    // Last read = `meta` row `chat_read:<trip id>`: the newest server `created_at` seen (same text format, so the
    // comparison is a string one); it only moves forward.
    nonisolated func observeHasUnread(_ tripId: TripID) -> AsyncStream<Bool> {
        let id = tripId.rawValue
        try? database.writer.write { db in
            try db.execute(sql: """
                INSERT OR IGNORE INTO meta (key, value)
                SELECT ?, COALESCE(MAX(created_at), '') FROM chat_messages WHERE trip_id = ?
                """, arguments: [Self.readKey(id), id])
        }
        return database.observe { db in
            try Bool.fetchOne(db, sql: """
                SELECT EXISTS (SELECT 1 FROM chat_messages m JOIN trips t ON t.id = m.trip_id
                WHERE m.trip_id = ? AND m.sender_member_id <> t.my_member_id
                AND m.created_at > COALESCE((SELECT value FROM meta WHERE key = ?), ''))
                """, arguments: [id, Self.readKey(id)]) ?? false
        }.removeDuplicates()
    }

    func markRead(_ tripId: TripID) async {
        let id = tripId.rawValue
        _ = try? await database.writer.write { db in
            try db.execute(sql: """
                INSERT OR REPLACE INTO meta (key, value)
                SELECT ?1, MAX(COALESCE((SELECT value FROM meta WHERE key = ?1), ''), COALESCE(MAX(created_at), ''))
                FROM chat_messages WHERE trip_id = ?2 AND version > 0
                """, arguments: [Self.readKey(id), id])
        }
    }

    private static func readKey(_ tripId: String) -> String { "chat_read:" + tripId }
}

package func makeChatSyncHandler() -> any SyncHandler { ChatSyncHandler() }

package func makeChatRepository(api: APIClient, database: AppDatabase, sync: SyncEngine) -> any ChatRepository {
    ChatStore(api: api, database: database, sync: sync)
}
