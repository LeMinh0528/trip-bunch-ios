import CoreModel
import Database
import Foundation
import GRDB
import NetworkClient
import PrepDomain
import Sync

// MARK: Row (LOCAL_DATA_MODEL §12; columns = openapi JSON names)

struct PrepRow: Codable, Equatable, Sendable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "prep_items"
    static let databaseColumnDecodingStrategy = DatabaseColumnDecodingStrategy.convertFromSnakeCase
    static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase

    var id, tripId, kind, title: String
    var note, assigneeMemberId: String?
    /// "YYYY-MM-DD".
    var dueDate: String?
    var doneAt: Date?
    var doneByMemberId: String?
    var createdByMemberId: String
    var createdAt, updatedAt: Date
    /// 0 while the create waits in the outbox, so any server version replaces it.
    var version: Int

    init(_ p: Components.Schemas.PrepItem) {
        id = p.id
        tripId = p.tripId
        kind = p.kind.rawValue
        title = p.title
        note = p.note
        assigneeMemberId = p.assigneeMemberId?.value1
        dueDate = p.dueDate
        doneAt = p.doneAt
        doneByMemberId = p.doneByMemberId?.value1
        createdByMemberId = p.createdByMemberId
        createdAt = p.createdAt
        updatedAt = p.updatedAt
        version = p.version
    }

    init(id: String, tripId: String, createdBy: String, draft: PrepDraft) {
        self.id = id
        self.tripId = tripId
        createdByMemberId = createdBy
        createdAt = Date()
        updatedAt = createdAt
        version = 0
        kind = draft.kind.rawValue
        title = ""
        assigneeMemberId = draft.assigneeId?.rawValue
        apply(draft)
    }

    mutating func apply(_ draft: PrepDraft) {
        kind = draft.kind.rawValue
        title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        note = text.isEmpty ? nil : text
        dueDate = draft.kind == .task ? draft.dueDate?.description : nil
    }

    /// `PrepItemUpdate` keys (create adds id + assignee).
    var fields: [String: Any] {
        ["kind": kind, "title": title, "note": note ?? NSNull(), "due_date": dueDate ?? NSNull()]
    }

    func domain(_ state: EntitySyncState?) -> PrepItem {
        PrepItem(
            id: PrepItemID(id), tripId: TripID(tripId), kind: PrepKind(rawValue: kind) ?? .task, title: title, note: note,
            assigneeId: assigneeMemberId.map { MemberID($0) }, dueDate: dueDate.flatMap(LocalDate.init(iso:)), doneAt: doneAt,
            doneBy: doneByMemberId.map { MemberID($0) }, createdBy: MemberID(createdByMemberId), createdAt: createdAt,
            syncStatus: state?.status ?? .synced
        )
    }

    /// A server item; `force` = my own 2xx response or a snapshot. A delete still waiting keeps the row away.
    static func save(_ p: Components.Schemas.PrepItem, force: Bool, db: GRDB.Database) throws {
        guard p.deletedAt == nil else {
            _ = try PrepRow.deleteOne(db, key: p.id)
            return
        }
        let deleting = try PendingMutation.filter(sql: "entity = 'prep_item' AND entity_id = ? AND op = 'delete'", arguments: [p.id])
            .fetchCount(db) > 0
        if deleting { return }
        if !force, let old = try PrepRow.fetchOne(db, key: p.id), p.version <= old.version { return }
        try PrepRow(p).save(db)
    }
}

// MARK: Sync handler (change entity `prep_items`, outbox entity `prep_item`)

/// Outbox payloads: create = `PrepItemCreate`; update = `{"action": "fields" | "done" | "assignee", …}`.
struct PrepSyncHandler: SyncHandler {
    let changeEntities: Set<Components.Schemas.ChangeEntity> = [.prepItems]
    let mutationEntities: Set<SyncEntity> = [.prepItem]

    func apply(_ change: Components.Schemas.ChangeItem, tripId: String, snapshot: Bool, db: GRDB.Database) throws {
        switch (change.op, change.data) {
        case (.delete, _): try PrepRow.deleteOne(db, key: change.id)
        case (.upsert, .PrepItem(let item)?): try PrepRow.save(item, force: snapshot, db: db)
        default: break
        }
    }

    func clear(tripId: String, db: GRDB.Database) throws {
        try PrepRow.filter(sql: "trip_id = ?", arguments: [tripId]).deleteAll(db)
    }

    func send(_ mutation: PendingMutation, api: APIClient) async throws -> @Sendable (GRDB.Database) throws -> Void {
        let id = mutation.entityId
        let clientAt = mutation.clientAt
        let payload = mutation.payloadObject
        var sent = payload
        sent["action"] = nil // client-only key of update rows
        let json = try JSONSerialization.data(withJSONObject: sent)
        switch mutation.operation {
        case .create:
            let body = try JSONDecoder().decode(Components.Schemas.PrepItemCreate.self, from: json)
            let tripId = mutation.tripId
            let item = try await api.call { client -> Components.Schemas.PrepItem in
                let output = try await client.createPrepItem(path: .init(tripId: tripId), body: .json(body))
                if case .created(let created) = output { return try created.body.json }
                return try output.ok.body.json // same id sent again (FR-SYNC-20)
            }
            return { try PrepRow.save(item, force: true, db: $0) }
        case .delete:
            _ = try await api.call { try await $0.deletePrepItem(path: .init(itemId: id)).noContent }
            return { _ = try PrepRow.deleteOne($0, key: id) }
        case .update:
            let item: Components.Schemas.PrepItem
            switch payload["action"] as? String {
            case "done":
                let on = payload["done"] as? Bool ?? true
                item = try await api.call { client in
                    on ? try await client.markPrepItemDone(path: .init(itemId: id), headers: .init(xClientAt: clientAt)).ok.body.json
                        : try await client.markPrepItemUndone(path: .init(itemId: id)).ok.body.json
                }
            case "assignee":
                let body = try JSONDecoder().decode(Components.Schemas.PrepAssignee.self, from: json)
                item = try await ExplicitNulls.$keys.withValue(["member_id"]) {
                    try await api.call { try await $0.setPrepItemAssignee(path: .init(itemId: id), body: .json(body)).ok.body.json }
                }
            default:
                let body = try JSONDecoder().decode(Components.Schemas.PrepItemUpdate.self, from: json)
                let cleared = Set(sent.filter { $0.value is NSNull }.map(\.key))
                item = try await ExplicitNulls.$keys.withValue(cleared) {
                    try await api.call { try await $0.updatePrepItem(path: .init(itemId: id), body: .json(body)).ok.body.json }
                }
            }
            return { try PrepRow.save(item, force: true, db: $0) }
        }
    }

    /// Dropped (discarded at SCR-025, or 409 — a claim someone else won): the server's copy of the item.
    /// ponytail: no `GET /prep-items/{id}`; the whole-trip snapshot of `/changes` is read once per conflict.
    func reload(_ mutation: PendingMutation, api: APIClient, database: AppDatabase) async {
        let tripId = mutation.tripId
        let id = mutation.entityId
        guard let page = try? await api.call({ try await $0.getTripChanges(path: .init(tripId: tripId), query: .init()).ok.body.json }) else { return }
        let current: Components.Schemas.PrepItem? = page.items.lazy.compactMap { change in
            if case .PrepItem(let item)? = change.data, item.id == id { return item }
            return nil
        }.first
        try? await database.writer.write { db in
            if let current { try PrepRow.save(current, force: true, db: db) } else { try PrepRow.deleteOne(db, key: id) }
        }
    }
}

// MARK: Repository

/// Prep items: GRDB is the source of truth (offline too), filled by delta pull (`PrepSyncHandler`); every write is a
/// local row + outbox row in one transaction (CODING_RULES §8.1), sent by `SyncEngine`.
actor PrepStore: PrepRepository {
    private let database: AppDatabase
    private let sync: SyncEngine

    init(database: AppDatabase, sync: SyncEngine) {
        self.database = database
        self.sync = sync
    }

    nonisolated func observeItems(_ tripId: TripID) -> AsyncStream<[PrepItem]> {
        let rows = database.observe { db in
            try PrepRow.filter(sql: "trip_id = ?", arguments: [tripId.rawValue]).order(sql: "created_at, id").fetchAll(db)
        }
        return combineLatest(rows, sync.observeEntityStatuses()).mapStream { rows, states in
            rows.map { $0.domain(states[$0.id]) }
        }.removeDuplicates()
    }

    nonisolated func observeConflicts(_ tripId: TripID) -> AsyncStream<(id: PrepItemID, assigneeId: MemberID?)> {
        let database = database
        return sync.takenLatest.stream().compactMapStream { event in
            guard let event, event.entity == .prepItem, event.tripId == tripId.rawValue else { return nil }
            let holder = try? database.writer.read { db in
                try String.fetchOne(db, sql: "SELECT assignee_member_id FROM prep_items WHERE id = ?", arguments: [event.entityId])
            }
            return (PrepItemID(event.entityId), holder.flatMap { $0 }.map { MemberID($0) })
        }
    }

    func create(_ tripId: TripID, drafts: [PrepDraft], createdBy: MemberID) async throws {
        try await database.writer.write { db in
            for draft in drafts {
                let row = PrepRow(id: PrepItemID.make().rawValue, tripId: tripId.rawValue, createdBy: createdBy.rawValue, draft: draft)
                try row.insert(db)
                var payload = row.fields.filter { !($0.value is NSNull) }
                payload["id"] = row.id
                if let assignee = row.assigneeMemberId { payload["assignee_member_id"] = assignee }
                try PendingMutation.enqueue(db, tripId: row.tripId, entity: .prepItem, entityId: row.id, op: .create,
                                            payload: payload, label: row.title)
            }
        }
        sync.kick(tripId.rawValue)
    }

    func update(_ id: PrepItemID, draft: PrepDraft) async throws {
        try await write(id) { row, db in
            let before = row.fields
            row.apply(draft)
            let changed = row.fields.filter { key, value in !((value as? NSObject)?.isEqual(before[key]) ?? false) }
            guard !changed.isEmpty else { return nil }
            // A still-queued create or field edit of the item absorbs the change.
            if var queued = try PendingMutation.filter(sql: """
                entity = 'prep_item' AND entity_id = ? AND status = 'queued'
                AND (op = 'create' OR (op = 'update' AND payload LIKE '%"action":"fields"%'))
                """, arguments: [row.id]).order(sql: "created_at DESC, rowid DESC").fetchOne(db) {
                var payload = queued.payloadObject
                for (key, value) in changed {
                    if queued.op == SyncOperation.create.rawValue, value is NSNull { payload.removeValue(forKey: key) } else { payload[key] = value }
                }
                queued.payload = String(decoding: try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]), as: UTF8.self)
                queued.label = row.title
                try queued.update(db)
                return nil
            }
            return changed.merging(["action": "fields"]) { a, _ in a }
        }
    }

    func setDone(_ id: PrepItemID, _ done: Bool, by member: MemberID) async throws {
        try await write(id, replacing: "done") { row, _ in
            row.doneAt = done ? Date() : nil
            row.doneByMemberId = done ? member.rawValue : nil
            return ["action": "done", "done": done]
        }
    }

    func setAssignee(_ id: PrepItemID, _ member: MemberID?) async throws {
        try await write(id, replacing: "assignee") { row, _ in
            row.assigneeMemberId = member?.rawValue
            return ["action": "assignee", "member_id": member?.rawValue ?? NSNull()]
        }
    }

    func delete(_ ids: [PrepItemID]) async throws {
        let trips = try await database.writer.write { db -> Set<String> in
            var trips: Set<String> = []
            for id in ids {
                guard let row = try PrepRow.fetchOne(db, key: id.rawValue) else { continue }
                let queued = PendingMutation.filter(sql: "entity = 'prep_item' AND entity_id = ? AND status = 'queued'", arguments: [row.id])
                let neverSent = try queued.filter(sql: "op = 'create'").fetchCount(db) > 0
                try queued.deleteAll(db) // a delete supersedes queued edits
                try row.delete(db)
                guard !neverSent else { continue } // never reached the server: just forget it
                try PendingMutation.enqueue(db, tripId: row.tripId, entity: .prepItem, entityId: row.id, op: .delete, label: row.title)
                trips.insert(row.tripId)
            }
            return trips
        }
        trips.forEach(sync.kick)
    }

    /// Changes the local row and queues the payload `change` returns (nil = nothing to send). `replacing`: a still-queued
    /// update of the same action is dropped first (only the last tap matters).
    private func write(
        _ id: PrepItemID, replacing action: String? = nil,
        _ change: @escaping @Sendable (inout PrepRow, GRDB.Database) throws -> [String: Any]?
    ) async throws {
        let tripId = try await database.writer.write { db -> String in
            guard var row = try PrepRow.fetchOne(db, key: id.rawValue) else { throw AppError(.notFound) }
            if let action {
                try PendingMutation.filter(sql: """
                    entity = 'prep_item' AND entity_id = ? AND status = 'queued' AND op = 'update' AND payload LIKE ?
                    """, arguments: [row.id, "%\"action\":\"\(action)\"%"]).deleteAll(db)
            }
            guard let payload = try change(&row, db) else {
                try row.update(db)
                return row.tripId
            }
            try row.update(db)
            try PendingMutation.enqueue(db, tripId: row.tripId, entity: .prepItem, entityId: row.id, op: .update,
                                        payload: payload, label: row.title)
            return row.tripId
        }
        sync.kick(tripId)
    }
}

package func makePrepRepository(database: AppDatabase, sync: SyncEngine) -> any PrepRepository {
    PrepStore(database: database, sync: sync)
}

package func makePrepSyncHandler() -> any SyncHandler { PrepSyncHandler() }
