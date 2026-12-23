import CoreModel
@testable import Database
import Foundation
import GRDB
@testable import NetworkClient
@testable import Sync
@testable import TripData
import XCTest

/// Local-mirror rules of LOCAL_DATA_MODEL §2 and the outbox rules of §12 / FR-SYNC-03/04, on an in-memory GRDB.
final class SyncTests: XCTestCase {
    private var database: AppDatabase!

    override func setUp() async throws {
        database = try AppDatabase(path: nil)
    }

    // MARK: Applying server data

    func testOlderOrEqualVersionOnlyRefreshesViewerColumns() throws {
        try write { try TripLocal.save(Self.trip(version: 2, title: "Đà Lạt", memberCount: 2), force: false, db: $0) }
        try write { try TripLocal.save(Self.trip(version: 2, title: "Stale title", memberCount: 3), force: false, db: $0) }
        let row = try XCTUnwrap(try read { try TripRow.fetchOne($0, key: "t1") })
        XCTAssertEqual(row.title, "Đà Lạt") // same version: content kept
        XCTAssertEqual(row.memberCount, 3) // viewer column: always overwritten

        try write { try TripLocal.save(Self.trip(version: 3, title: "Đà Lạt 2026", memberCount: 3), force: false, db: $0) }
        XCTAssertEqual(try read { try TripRow.fetchOne($0, key: "t1")?.title }, "Đà Lạt 2026")
    }

    func testForceOverwritesEqualVersion() throws {
        try write { try TripLocal.save(Self.trip(version: 1, title: "A"), force: false, db: $0) }
        try write { try TripLocal.save(Self.trip(version: 1, title: "B"), force: true, db: $0) } // 2xx of my own write
        XCTAssertEqual(try read { try TripRow.fetchOne($0, key: "t1")?.title }, "B")
    }

    func testPendingFavoriteSurvivesAPull() throws {
        try write { db in
            try TripLocal.save(Self.trip(version: 1, isFavorite: false), force: false, db: db)
            try db.execute(sql: "UPDATE trips SET is_favorite = 1 WHERE id = 't1'")
            try PendingMutation.enqueue(db, tripId: "t1", entity: .tripFavorite, entityId: "t1", op: .update,
                                        payload: ["is_favorite": true], label: "Đà Lạt")
        }
        try write { try TripLocal.save(Self.trip(version: 2, isFavorite: false), force: false, db: $0) }
        XCTAssertEqual(try read { try TripRow.fetchOne($0, key: "t1")?.isFavorite }, true)
    }

    func testTombstoneRemovesTripButKeepsItsOutbox() throws {
        try write { db in
            try TripLocal.save(Self.trip(version: 1), force: false, db: db)
            try PendingMutation.enqueue(db, tripId: "t1", entity: .tripFavorite, entityId: "t1", op: .update, label: "x")
        }
        try write { try TripLocal.save(Self.trip(version: 2, deleted: true), force: false, db: $0) }
        XCTAssertNil(try read { try TripRow.fetchOne($0, key: "t1") })
        XCTAssertEqual(try read { try PendingMutation.fetchCount($0) }, 1) // FR-SYNC-08
    }

    func testOwnerChangeWipesEverything() throws {
        try database.resetIfOwnerChanged(userId: "u1")
        try write { try TripLocal.save(Self.trip(version: 1), force: false, db: $0) }
        try database.resetIfOwnerChanged(userId: "u1") // same user: kept
        XCTAssertEqual(try read { try TripRow.fetchCount($0) }, 1)
        try database.resetIfOwnerChanged(userId: "u2")
        XCTAssertEqual(try read { try TripRow.fetchCount($0) }, 0)
    }

    // MARK: Outbox

    func testHeadIsOldestRowInAnyStatus() throws {
        try write { db in
            for label in ["first", "second"] {
                try PendingMutation.enqueue(db, tripId: "t1", entity: .tripFavorite, entityId: "t1", op: .update, label: label)
            }
            try db.execute(sql: "UPDATE pending_mutations SET status = 'rejected' WHERE label = 'first'")
        }
        let head = try XCTUnwrap(try read { try PendingMutation.head($0, tripId: "t1") })
        XCTAssertEqual(head.label, "first") // a rejected head blocks the trip (FR-SYNC-03)
        XCTAssertEqual(head.state, .rejected)
    }

    func testOutcomeOfAFailedSend() {
        XCTAssertEqual(SyncEngine.outcome(.versionConflict, sessionGone: false, cancelled: false), .conflict)
        XCTAssertEqual(SyncEngine.outcome(.network, sessionGone: false, cancelled: false), .retryLater)
        XCTAssertEqual(SyncEngine.outcome(.server, sessionGone: false, cancelled: false), .retryLater)
        XCTAssertEqual(SyncEngine.outcome(.tripLocked, sessionGone: false, cancelled: false), .rejected)
        XCTAssertEqual(SyncEngine.outcome(.validation, sessionGone: false, cancelled: false), .rejected)
        XCTAssertEqual(SyncEngine.outcome(.forbidden, sessionGone: true, cancelled: false), .stop) // 401, refresh gone
        XCTAssertEqual(SyncEngine.backoff(attempts: 1), 1)
        XCTAssertEqual(SyncEngine.backoff(attempts: 4), 8)
        XCTAssertEqual(SyncEngine.backoff(attempts: 20), 300)
    }

    // MARK: Explicit null (PATCH clears a field)

    func testExplicitNullsAddsMissingKeys() throws {
        let body = Data(#"{"version":3,"title":"A"}"#.utf8)
        let sent = try XCTUnwrap(try ExplicitNullsMiddleware.addingNulls(["end_date", "title"], to: body))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: sent) as? [String: Any])
        XCTAssertTrue(json["end_date"] is NSNull)
        XCTAssertEqual(json["title"] as? String, "A") // present keys are never replaced
        XCTAssertEqual(json["version"] as? Int, 3)
    }

    // MARK: Helpers

    private func write(_ body: (GRDB.Database) throws -> Void) throws { try database.writer.write(body) }
    private func read<T>(_ body: (GRDB.Database) throws -> T) throws -> T { try database.writer.read(body) }

    private static func trip(
        version: Int, title: String = "Đà Lạt", memberCount: Int = 1, isFavorite: Bool = false, deleted: Bool = false
    ) throws -> Components.Schemas.Trip {
        let json = """
        {"id":"t1","title":"\(title)","description":"d","icon":"plane","color":"blue","timezone":"Asia/Ho_Chi_Minh",
         "base_currency":"VND","status":"planning","member_count":\(memberCount),"member_preview":[],
         "created_at":"2026-11-29T00:00:00Z","updated_at":"2026-11-29T00:00:00Z",
         \(deleted ? #""deleted_at":"2026-11-29T01:00:00Z","# : "")
         "version":\(version),"chat_enabled":false,"me":{"member_id":"m1","role":"owner","is_favorite":\(isFavorite)}}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Components.Schemas.Trip.self, from: Data(json.utf8))
    }
}
