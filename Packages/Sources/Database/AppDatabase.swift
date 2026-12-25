import Foundation
package import GRDB

/// The local SQLite mirror (LOCAL_DATA_MODEL §12): server tables of the domains that are online, the outbox and the
/// delta-pull cursors. Column names = JSON field names of openapi.yaml (`Trip.me.*` flattened). Data of one signed-in
/// user only: `resetIfOwnerChanged` wipes it when another account (or nobody) is signed in.
package final class AppDatabase: Sendable {
    package let writer: any DatabaseWriter

    /// nil path = in memory (tests, or when the file cannot be opened).
    package init(path: String?) throws {
        writer = try path.map { try DatabasePool(path: $0) } ?? DatabaseQueue()
        try Self.migrator.migrate(writer)
    }

    /// `Application Support/TripBunch/db.sqlite`; falls back to memory (data comes back with the next sync).
    package static func openDefault() -> AppDatabase {
        do {
            let folder = try FileManager.default
                .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("TripBunch", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return try AppDatabase(path: folder.appendingPathComponent("db.sqlite").path)
        } catch {
            // ponytail: no repair of a corrupt file; the in-memory DB keeps the app usable online.
            return try! AppDatabase(path: nil) // an in-memory DB with our own schema cannot fail to open
        }
    }

    /// Observes `fetch` (GRDB ValueObservation): emits now and after every committed change of the tables it read.
    package func observe<T: Sendable>(_ fetch: @escaping @Sendable (GRDB.Database) throws -> T) -> AsyncStream<T> {
        let writer = writer
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                do {
                    for try await value in ValueObservation.tracking(fetch).values(in: writer) { continuation.yield(value) }
                } catch {}
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Empties every table when the signed-in user is not the one the data belongs to (sign-out, guest moved to
    /// another account, MOBILE §5.1). The outbox goes too: its writes belonged to that session.
    package func resetIfOwnerChanged(userId: String?) throws {
        try writer.write { db in
            let owner = try String.fetchOne(db, sql: "SELECT value FROM meta WHERE key = 'owner'")
            guard owner != userId else { return }
            for table in Self.dataTables { try db.execute(sql: "DELETE FROM \(table)") }
            try db.execute(sql: "DELETE FROM meta WHERE key LIKE 'chat_read:%'") // ChatStore last-read marks
            try db.execute(sql: "INSERT OR REPLACE INTO meta (key, value) VALUES ('owner', ?)", arguments: [userId])
        }
    }

    /// Tables `resetIfOwnerChanged` empties; later migrations append theirs.
    private static let dataTables = [
        "trips", "trip_members", "trip_fx_rates", "pending_mutations", "sync_state", "trip_days", "places", "place_votes",
        "expenses", "expense_payers", "expense_splits", "settlements", "history_page", "chat_messages", "prep_items",
        "place_locate_pending",
    ]

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1_trips_outbox") { db in
            try db.execute(sql: """
                CREATE TABLE meta (key TEXT NOT NULL PRIMARY KEY, value TEXT);
                CREATE TABLE trips (
                    id TEXT NOT NULL PRIMARY KEY,
                    title TEXT NOT NULL,
                    description TEXT NOT NULL,
                    icon TEXT NOT NULL,
                    color TEXT NOT NULL,
                    start_date TEXT,
                    end_date TEXT,
                    destination_name TEXT,
                    timezone TEXT NOT NULL,
                    base_currency TEXT NOT NULL,
                    status TEXT NOT NULL,
                    member_count INTEGER NOT NULL DEFAULT 1,
                    member_preview TEXT,
                    my_member_id TEXT NOT NULL,
                    my_role TEXT NOT NULL,
                    is_favorite INTEGER NOT NULL DEFAULT 0,
                    favorited_at TEXT,
                    join_url TEXT,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL,
                    archived_at TEXT,
                    deleted_at TEXT,
                    version INTEGER NOT NULL
                );
                CREATE TABLE trip_members (
                    id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    user_id TEXT,
                    display_name TEXT NOT NULL,
                    nickname TEXT,
                    role TEXT NOT NULL,
                    is_placeholder INTEGER NOT NULL,
                    claimed_at TEXT,
                    joined_at TEXT NOT NULL,
                    left_at TEXT,
                    merged_into_member_id TEXT,
                    version INTEGER NOT NULL
                );
                CREATE INDEX trip_members_trip_idx ON trip_members (trip_id);
                CREATE TABLE trip_fx_rates (
                    trip_id TEXT NOT NULL,
                    currency TEXT NOT NULL,
                    rate_to_base TEXT NOT NULL,
                    updated_by_member_id TEXT NOT NULL,
                    updated_at TEXT NOT NULL,
                    PRIMARY KEY (trip_id, currency)
                );
                CREATE TABLE pending_mutations (
                    op_id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    entity TEXT NOT NULL,
                    entity_id TEXT NOT NULL,
                    op TEXT NOT NULL CHECK (op IN ('create', 'update', 'delete')),
                    payload TEXT NOT NULL,
                    base_version INTEGER,
                    client_at TEXT NOT NULL,
                    status TEXT NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'sending', 'rejected')),
                    attempts INTEGER NOT NULL DEFAULT 0,
                    last_error TEXT,
                    next_attempt_at TEXT,
                    created_at TEXT NOT NULL,
                    label TEXT NOT NULL DEFAULT ''
                );
                CREATE INDEX pending_mutations_trip_idx ON pending_mutations (trip_id, created_at);
                CREATE TABLE sync_state (trip_id TEXT NOT NULL PRIMARY KEY, cursor INTEGER, last_synced_at TEXT);
                """)
        }
        migrator.registerMigration("v2_itinerary") { db in
            // ponytail: no UNIQUE (trip_id, date) as in LOCAL_DATA_MODEL: re-dated days arrive one change at a time and
            // would collide midway; the server keeps the rule.
            try db.execute(sql: """
                CREATE TABLE trip_days (
                    id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    date TEXT NOT NULL,
                    note TEXT,
                    version INTEGER NOT NULL
                );
                CREATE INDEX trip_days_trip_idx ON trip_days (trip_id, date);
                CREATE TABLE places (
                    id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    day_id TEXT,
                    position TEXT NOT NULL,
                    name TEXT NOT NULL,
                    kind TEXT NOT NULL DEFAULT 'place',
                    planned_start_time TEXT,
                    planned_duration_min INTEGER,
                    estimated_costs TEXT NOT NULL DEFAULT '[]',
                    note TEXT,
                    url TEXT,
                    category TEXT NOT NULL DEFAULT 'food',
                    address TEXT,
                    from_wishlist INTEGER NOT NULL DEFAULT 0,
                    created_by_member_id TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL,
                    deleted_at TEXT,
                    version INTEGER NOT NULL
                );
                CREATE INDEX places_trip_day_pos_idx ON places (trip_id, day_id, position);
                CREATE TABLE place_votes (
                    place_id TEXT NOT NULL,
                    member_id TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    PRIMARY KEY (place_id, member_id)
                );
                -- Cursors taken before these tables existed skipped their entities: pull every trip in full again.
                DELETE FROM sync_state;
                """)
        }
        migrator.registerMigration("v3_expenses") { db in
            try db.execute(sql: """
                CREATE TABLE expenses (
                    id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    kind TEXT NOT NULL,
                    title TEXT NOT NULL,
                    amount INTEGER NOT NULL,
                    currency TEXT NOT NULL,
                    fx_rate TEXT NOT NULL,
                    fx_source TEXT,
                    amount_base INTEGER NOT NULL,
                    category TEXT NOT NULL,
                    spent_at TEXT NOT NULL,
                    split_method TEXT NOT NULL,
                    note TEXT,
                    created_by_member_id TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL,
                    deleted_at TEXT,
                    version INTEGER NOT NULL
                );
                CREATE INDEX expenses_trip_spent_idx ON expenses (trip_id, spent_at);
                CREATE TABLE expense_payers (
                    expense_id TEXT NOT NULL,
                    member_id TEXT NOT NULL,
                    amount INTEGER NOT NULL,
                    amount_base INTEGER NOT NULL,
                    PRIMARY KEY (expense_id, member_id)
                );
                CREATE TABLE expense_splits (
                    expense_id TEXT NOT NULL,
                    member_id TEXT NOT NULL,
                    input_value TEXT,
                    amount INTEGER NOT NULL,
                    amount_base INTEGER NOT NULL,
                    PRIMARY KEY (expense_id, member_id)
                );
                -- Cursors taken before these tables existed skipped expenses: pull every trip in full again.
                DELETE FROM sync_state;
                """)
        }
        migrator.registerMigration("v4_settlements_history") { db in
            try db.execute(sql: """
                CREATE TABLE settlements (
                    id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    plan_round INTEGER NOT NULL,
                    from_member_id TEXT NOT NULL,
                    to_member_id TEXT NOT NULL,
                    amount INTEGER NOT NULL,
                    status TEXT NOT NULL,
                    paid_at TEXT,
                    cancelled_at TEXT,
                    version INTEGER NOT NULL
                );
                CREATE INDEX settlements_trip_idx ON settlements (trip_id);
                CREATE TABLE history_page (
                    event_id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    category TEXT NOT NULL,
                    type TEXT NOT NULL,
                    actor_member_id TEXT,
                    entity_id TEXT NOT NULL,
                    data TEXT NOT NULL,
                    occurred_at TEXT NOT NULL
                );
                CREATE INDEX history_page_trip_idx ON history_page (trip_id, occurred_at);
                -- Cursors taken before `settlements` existed skipped them: pull every trip in full again.
                DELETE FROM sync_state;
                """)
        }
        migrator.registerMigration("v5_chat") { db in
            // Chat rows live as long as their trip, and an archived trip has none (CHAT.md §7.4, R7): triggers keep
            // that whichever module writes `trips`.
            try db.execute(sql: """
                ALTER TABLE trips ADD COLUMN chat_enabled INTEGER NOT NULL DEFAULT 0;
                CREATE TABLE chat_messages (
                    id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    sender_member_id TEXT NOT NULL,
                    body TEXT NOT NULL,
                    version INTEGER NOT NULL,
                    created_at TEXT NOT NULL
                );
                CREATE INDEX chat_messages_trip_idx ON chat_messages (trip_id, created_at, id);
                CREATE TRIGGER chat_messages_trip_deleted AFTER DELETE ON trips
                BEGIN DELETE FROM chat_messages WHERE trip_id = OLD.id; END;
                CREATE TRIGGER chat_messages_trip_archived AFTER UPDATE OF archived_at ON trips WHEN NEW.archived_at IS NOT NULL
                BEGIN DELETE FROM chat_messages WHERE trip_id = NEW.id; END;
                -- Local trips have no `chat_enabled` yet: pull every trip in full again.
                DELETE FROM sync_state;
                """)
        }
        migrator.registerMigration("v6_place_location") { db in
            // Trip map (SCR-038): `Place.location` flattened to two columns, both null or both set.
            try db.execute(sql: """
                ALTER TABLE places ADD COLUMN lat REAL;
                ALTER TABLE places ADD COLUMN lng REAL;
                -- Local places have no location yet: pull every trip in full again.
                DELETE FROM sync_state;
                """)
        }
        migrator.registerMigration("v7_prep_items") { db in
            // Thẻ Chuẩn bị (SCR-036): shared tasks / items of a trip, one assignee each. Rows go with their trip.
            try db.execute(sql: """
                CREATE TABLE prep_items (
                    id TEXT NOT NULL PRIMARY KEY,
                    trip_id TEXT NOT NULL,
                    kind TEXT NOT NULL,
                    title TEXT NOT NULL,
                    note TEXT,
                    assignee_member_id TEXT,
                    due_date TEXT,
                    done_at TEXT,
                    done_by_member_id TEXT,
                    created_by_member_id TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL,
                    version INTEGER NOT NULL
                );
                CREATE INDEX prep_items_trip_idx ON prep_items (trip_id, created_at);
                CREATE TRIGGER prep_items_trip_deleted AFTER DELETE ON trips
                BEGIN DELETE FROM prep_items WHERE trip_id = OLD.id; END;
                -- Cursors taken before this table existed skipped prep items: pull every trip in full again.
                DELETE FROM sync_state;
                """)
        }
        migrator.registerMigration("v8_place_location_manual") { db in
            // Trip map: hand-placed pins (`location.manual`) and addresses to look up once online (SCR-007).
            // Pins stored before the flag may be hand-placed: keep them, like the server migration does.
            try db.execute(sql: """
                ALTER TABLE places ADD COLUMN location_manual INTEGER NOT NULL DEFAULT 0;
                UPDATE places SET location_manual = 1 WHERE lat IS NOT NULL;
                CREATE TABLE place_locate_pending (place_id TEXT NOT NULL PRIMARY KEY, address TEXT NOT NULL);
                """)
        }
        return migrator
    }
}
