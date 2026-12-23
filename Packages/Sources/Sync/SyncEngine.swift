import CoreModel
import Database
import Foundation
package import GRDB
package import NetworkClient

/// What a Data module plugs into the engine for the entities it owns (CODING_RULES §2.2 `<D>MutationHandler`):
/// how to apply a delta-pull item to its tables and how to send one of its outbox rows. Sync never imports a Data
/// module; AppComposition hands the handlers over.
package protocol SyncHandler: Sendable {
    /// `ChangeItem.entity` values applied by `apply`.
    var changeEntities: Set<Components.Schemas.ChangeEntity> { get }
    /// `pending_mutations.entity` values sent by `send`.
    var mutationEntities: Set<SyncEntity> { get }
    /// Applies one change (LOCAL_DATA_MODEL §2 rules). `snapshot`: full trip download, overwrite whatever version is local.
    func apply(_ change: Components.Schemas.ChangeItem, tripId: String, snapshot: Bool, db: GRDB.Database) throws
    /// Deletes this domain's rows of a trip (full snapshot about to be written, or the user is no longer a member).
    func clear(tripId: String, db: GRDB.Database) throws
    /// Sends one mutation; returns what to write when it succeeded (2xx response over the local row, LOCAL_DATA_MODEL §2).
    func send(_ mutation: PendingMutation, api: APIClient) async throws -> @Sendable (GRDB.Database) throws -> Void
    /// The mutation was dropped (discarded at SCR-025, or 409 VERSION_CONFLICT): put the server's latest in the DB.
    func reload(_ mutation: PendingMutation, api: APIClient, database: AppDatabase) async
}

/// Outbox sender + delta pull (MOBILE §2.1, Domain Requirements §9). One sending task per trip (sequential inside a trip,
/// parallel between trips); the head of a trip's queue in `rejected` stops that trip until SCR-025 resolves it.
/// Delta pull runs on launch, foreground, reconnect, background task, when a trip is opened and on every realtime
/// message (`RealtimeClient`, FR-SYNC-07).
package final class SyncEngine: SyncRepository, @unchecked Sendable {
    private let database: AppDatabase
    private let api: APIClient
    private let handlers: [any SyncHandler]
    private let lock = NSLock()
    /// Guarded by `lock`.
    private var senders: [String: (id: UUID, task: Task<Void, Never>)] = [:]
    private var pulls: [String: Task<Void, Never>] = [:]
    private var pullAgain: Set<String> = []
    private var eventObservers: [UUID: AsyncStream<InAppEvent>.Continuation] = [:]

    package init(database: AppDatabase, api: APIClient, handlers: [any SyncHandler]) {
        self.database = database
        self.api = api
        self.handlers = handlers
        // Rows still `sending` were cut off when the app was killed (AC-SYNC-03).
        try? database.writer.write { try $0.execute(sql: "UPDATE pending_mutations SET status = 'queued' WHERE status = 'sending'") }
    }

    // MARK: Triggers

    /// Starts sending the trip's queue if it is not already running (after a local write).
    package func kick(_ tripId: String) {
        lock.withLock {
            guard senders[tripId] == nil else { return }
            let id = UUID()
            let task = Task { [weak self] in
                await self?.sendQueue(tripId)
                self?.lock.withLock { if self?.senders[tripId]?.id == id { self?.senders[tripId] = nil } }
            }
            senders[tripId] = (id, task)
        }
    }

    /// Launch, foreground, network back, background task: retry every queue now (backoff waits are skipped) and pull
    /// every local trip.
    package func syncAll() async {
        let tripIds = (try? await database.writer.write { db -> [String] in
            try db.execute(sql: "UPDATE pending_mutations SET next_attempt_at = NULL WHERE status = 'queued'")
            return try String.fetchAll(db, sql: "SELECT id FROM trips UNION SELECT trip_id FROM pending_mutations")
        }) ?? []
        lock.withLock {
            senders.values.forEach { $0.task.cancel() } // a sleeping backoff restarts without waiting
            senders = [:]
        }
        tripIds.forEach(kick)
        await withTaskGroup(of: Void.self) { group in
            for id in tripIds { group.addTask { await self.pull(id) } }
        }
    }

    /// Delta pull of one trip (full snapshot when there is no cursor yet or after 410). A call while a run is going
    /// joins it and marks the trip: the run then pulls once more, so a change committed after the running pull read
    /// the server (e.g. a realtime message arriving mid-pull) is not left out until the next trigger.
    package func pull(_ tripId: String) async {
        let task = lock.withLock { () -> Task<Void, Never> in
            if let running = pulls[tripId] {
                pullAgain.insert(tripId)
                return running
            }
            let task = Task { [weak self] in
                var again = true
                while again {
                    guard let self else { return }
                    await self.runPull(tripId)
                    again = self.lock.withLock {
                        if self.pullAgain.remove(tripId) != nil { return true }
                        self.pulls[tripId] = nil
                        return false
                    }
                }
            }
            pulls[tripId] = task
            return task
        }
        await task.value
    }

    // MARK: Data-module API

    /// entityId → badge state, for every entity that still has a mutation (FR-SYNC-05).
    package func observeEntityStatuses() -> AsyncStream<[String: EntitySyncState]> {
        database.observe { db in try PendingMutation.order(sql: "created_at, rowid").fetchAll(db) }.mapStream { rows in
            var map: [String: EntitySyncState] = [:]
            for row in rows {
                if row.state == .rejected {
                    map[row.entityId] = EntitySyncState(status: .rejected, rejectReason: Self.reason(row.lastError))
                } else if map[row.entityId] == nil {
                    map[row.entityId] = EntitySyncState(status: .pending, rejectReason: nil)
                }
            }
            return map
        }
    }

    /// Entities whose queued write hit 409 VERSION_CONFLICT and were replaced by the server's latest (FR-SYNC-04):
    /// screens showing them say "Mục này vừa được sửa ở nơi khác…" (`sync_taken_latest`). nil until the first one.
    package let takenLatest = Broadcast<TakenLatest?>(nil)

    /// Realtime `join_request.changed` (Owner only, no delta pull): (trip id, request id); TripStore reloads the
    /// pending list and reports a new request.
    package let joinRequestChanged = Broadcast<(tripId: String, requestId: String)?>(nil)

    /// Banners found outside a delta pull (a new join request).
    package func emit(_ event: InAppEvent) {
        let observers = lock.withLock { Array(eventObservers.values) }
        observers.forEach { $0.yield(event) }
    }

    /// What other members just did, from each delta pull once it committed (in-app banners, wireframe 14).
    /// Full snapshots never report anything.
    package func observeInAppEvents() -> AsyncStream<InAppEvent> {
        AsyncStream { continuation in
            let id = UUID()
            lock.withLock { eventObservers[id] = continuation }
            continuation.onTermination = { [weak self] _ in self?.lock.withLock { self?.eventObservers[id] = nil } }
        }
    }

    // MARK: SyncRepository

    package func observeState() -> AsyncStream<SyncState> {
        database.observe { db in
            (try PendingMutation.order(sql: "created_at, rowid").fetchAll(db), Set(try String.fetchAll(db, sql: "SELECT id FROM trips")))
        }.mapStream { rows, trips in
            let items = rows.map { row in
                SyncItem(
                    id: MutationID(row.opId), tripId: TripID(row.tripId), entity: row.kind ?? .expense, entityId: row.entityId,
                    label: row.label, operation: row.operation, status: row.state, clientAt: row.clientAt,
                    rejectReason: row.state == .rejected ? Self.reason(row.lastError) : nil,
                    isOrphan: !trips.contains(row.tripId) // left / removed from the trip (FR-SYNC-08)
                )
            }
            let queues = Dictionary(grouping: items, by: \.tripId).map { TripSyncState(tripId: $0.key, items: $0.value) }
            return SyncState(trips: queues.sorted { lhs, rhs in
                if lhs.isPaused != rhs.isPaused { return lhs.isPaused }
                return (lhs.items.first?.clientAt ?? .distantFuture) < (rhs.items.first?.clientAt ?? .distantFuture)
            })
        }
    }

    package func discard(_ id: MutationID) async throws {
        guard let row = try await database.writer.write({ db -> PendingMutation? in
            let row = try PendingMutation.fetchOne(db, key: id.rawValue)
            try PendingMutation.deleteOne(db, key: id.rawValue)
            return row
        }) else { return }
        await handler(for: row.kind)?.reload(row, api: api, database: database)
        kick(row.tripId)
    }

    package func retry(_ id: MutationID) async throws {
        let tripId = try await database.writer.write { db -> String? in
            try db.execute(sql: """
                UPDATE pending_mutations SET status = 'queued', last_error = NULL, next_attempt_at = NULL WHERE op_id = ?
                """, arguments: [id.rawValue])
            return try String.fetchOne(db, sql: "SELECT trip_id FROM pending_mutations WHERE op_id = ?", arguments: [id.rawValue])
        }
        if let tripId { kick(tripId) }
    }

    // MARK: Sending

    /// Takes the head of the trip's queue until it is empty, rejected, offline-backed-off or the session is gone
    /// (FR-SYNC-03/04). A cancelled task leaves its row `queued`.
    private func sendQueue(_ tripId: String) async {
        while !Task.isCancelled {
            guard await api.session.current != nil, !api.upgradeRequired.current else { return }
            guard let head = try? await database.writer.read({ try PendingMutation.head($0, tripId: tripId) }),
                  head.state != .rejected else { return }
            if let next = head.nextAttemptAt, next > Date() {
                try? await Task.sleep(nanoseconds: UInt64(max(0, next.timeIntervalSinceNow) * 1_000_000_000))
                continue
            }
            guard let handler = handler(for: head.kind) else {
                _ = try? await database.writer.write { try PendingMutation.deleteOne($0, key: head.opId) }
                continue
            }
            _ = try? await database.writer.write { db in
                try db.execute(sql: "UPDATE pending_mutations SET status = 'sending', attempts = attempts + 1 WHERE op_id = ?",
                               arguments: [head.opId])
            }
            do {
                let applyResponse = try await handler.send(head, api: api)
                try await database.writer.write { db in
                    try applyResponse(db)
                    _ = try PendingMutation.deleteOne(db, key: head.opId)
                }
            } catch {
                guard await settle(head, after: error, handler: handler) else { return }
            }
        }
    }

    /// Records the outcome of a failed send; false = stop this trip's queue for now.
    private func settle(_ row: PendingMutation, after error: any Error, handler: any SyncHandler) async -> Bool {
        let code = (error as? AppError)?.code
        let sessionGone = await api.session.current == nil
        switch Self.outcome(code, sessionGone: sessionGone, cancelled: error is CancellationError) {
        case .conflict:
            // Latest version wins (FR-SYNC-04): drop the mutation, then fetch what the server has.
            _ = try? await database.writer.write { try PendingMutation.deleteOne($0, key: row.opId) }
            await handler.reload(row, api: api, database: database)
            takenLatest.send(TakenLatest(tripId: row.tripId, entity: row.kind, entityId: row.entityId))
            return true
        case .retryLater:
            let wait = Self.backoff(attempts: row.attempts + 1)
            _ = try? await database.writer.write { db in
                try db.execute(sql: """
                    UPDATE pending_mutations SET status = 'queued', next_attempt_at = ?, last_error = ? WHERE op_id = ?
                    """, arguments: [Date().addingTimeInterval(wait), code?.rawValue, row.opId])
            }
            return true
        case .stop:
            _ = try? await database.writer.write { db in
                try db.execute(sql: "UPDATE pending_mutations SET status = 'queued' WHERE op_id = ?", arguments: [row.opId])
            }
            return false
        case .rejected:
            _ = try? await database.writer.write { db in
                try db.execute(sql: "UPDATE pending_mutations SET status = 'rejected', last_error = ? WHERE op_id = ?",
                               arguments: [code?.rawValue, row.opId])
            }
            return false
        }
    }

    enum Outcome: Equatable { case conflict, retryLater, stop, rejected }

    /// Network / 5xx / 429 → retry with backoff (forever, FR-SYNC-03); 409 VERSION_CONFLICT → latest wins; session
    /// gone or cancelled → keep queued; any other refusal (TRIP_LOCKED, 422, 403, 404…) → rejected (FR-SYNC-04).
    static func outcome(_ code: AppError.Code?, sessionGone: Bool, cancelled: Bool) -> Outcome {
        if cancelled || sessionGone { return .stop }
        switch code {
        case .versionConflict: return .conflict
        case .network, .server, .rateLimited, nil: return .retryLater
        default: return .rejected
        }
    }

    /// 1s, 2s, 4s… capped at 5 minutes (FR-SYNC-03).
    static func backoff(attempts: Int) -> TimeInterval {
        min(300, pow(2, Double(max(0, attempts - 1))))
    }

    // MARK: Pulling

    private func runPull(_ tripId: String) async {
        let found = await pullPages(tripId)
        guard !found.isEmpty, let events = try? await database.writer.read({ db in
            try found.compactMap { try InAppEvents.event($0, tripId: tripId, db: db) }
        }) else { return }
        events.forEach(emit)
    }

    /// Pulls until the trip is up to date; returns the transitions seen in what other members changed.
    private func pullPages(_ tripId: String) async -> [InAppTransition] {
        var found: [InAppTransition] = []
        var cursor = try? await database.writer.read { db in
            try Int64.fetchOne(db, sql: "SELECT cursor FROM sync_state WHERE trip_id = ?", arguments: [tripId])
        }
        while !Task.isCancelled {
            let page: Components.Schemas.ChangePage
            do {
                let since = cursor
                page = try await api.call {
                    try await $0.getTripChanges(path: .init(tripId: tripId), query: .init(since: since)).ok.body.json
                }
            } catch let error as AppError where error.code == .gone {
                cursor = nil // 410 CURSOR_EXPIRED: download the whole trip again (FR-SYNC-24)
                continue
            } catch let error as AppError where error.code == .notFound || error.code == .forbidden {
                if await api.session.current != nil { removeTrip(tripId) } // no longer a member (FR-SYNC-08)
                return found
            } catch {
                return found // offline / server down: next trigger tries again
            }
            let snapshot = cursor == nil
            do {
                found += try await database.writer.write { [handlers] db -> [InAppTransition] in
                    var seen: [InAppTransition] = []
                    if snapshot { for handler in handlers { try handler.clear(tripId: tripId, db: db) } }
                    for item in page.items {
                        let watched = snapshot ? nil : try InAppEvents.watch(item, db: db)
                        try handlers.first { $0.changeEntities.contains(item.entity) }?
                            .apply(item, tripId: tripId, snapshot: snapshot, db: db)
                        if let watched {
                            seen += try InAppEvents.transitions(item, table: watched.table, before: watched.before, db: db)
                        }
                    }
                    try db.execute(sql: "INSERT OR REPLACE INTO sync_state (trip_id, cursor, last_synced_at) VALUES (?, ?, ?)",
                                   arguments: [tripId, page.nextCursor, Date()])
                    return seen
                }
            } catch {
                return found
            }
            cursor = page.nextCursor
            if !page.hasMore { return found }
        }
        return found
    }

    /// Every local row of the trip goes, its outbox stays (shown as orphan at SCR-025, FR-SYNC-08).
    private func removeTrip(_ tripId: String) {
        try? database.writer.write { [handlers] db in
            for handler in handlers { try handler.clear(tripId: tripId, db: db) }
            try db.execute(sql: "DELETE FROM trips WHERE id = ?", arguments: [tripId])
            try db.execute(sql: "DELETE FROM sync_state WHERE trip_id = ?", arguments: [tripId])
        }
    }

    // MARK: Helpers

    private func handler(for entity: SyncEntity?) -> (any SyncHandler)? {
        entity.flatMap { entity in handlers.first { $0.mutationEntities.contains(entity) } }
    }

    /// `last_error` holds the `AppError.Code` the server answered.
    static func reason(_ code: String?) -> RejectReason {
        switch code.flatMap(AppError.Code.init(rawValue:)) {
        case .tripLocked: .tripLocked
        case .forbidden: .forbidden
        case .notFound: .notMember
        default: .validation
        }
    }
}

/// One 409 resolved by taking the server's version (`SyncEngine.takenLatest`); a new value per conflict.
package struct TakenLatest: Sendable {
    package let id = UUID()
    package let tripId: String
    package let entity: SyncEntity?
    package let entityId: String
}
