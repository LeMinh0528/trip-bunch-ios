import CoreModel
@testable import Database
import Foundation
import GRDB
@testable import ItineraryData
import ItineraryDomain
@testable import NetworkClient
@testable import Sync
@testable import TripData
import XCTest

/// Itinerary local rules: fractional positions, offline writes with real payloads, coalescing, votes vs pulls.
final class ItineraryTests: XCTestCase {
    private var database: AppDatabase!
    private var store: ItineraryStore!

    override func setUp() async throws {
        database = try AppDatabase(path: nil)
        // No session → the engine never sends; the outbox rows stay for the assertions.
        let api = APIClient(baseURL: URL(string: "http://localhost:1/v1")!, appVersion: "1.0.0")
        await api.session.save(nil)
        let engine = SyncEngine(database: database, api: api, handlers: [ItinerarySyncHandler()])
        store = ItineraryStore(api: api, database: database, sync: engine)
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO trips (id, title, description, icon, color, timezone, base_currency, status, my_member_id, my_role,
                                   created_at, updated_at, version)
                VALUES ('t1', 'Đà Lạt', 'd', 'plane', 'blue', 'Asia/Ho_Chi_Minh', 'VND', 'planning', 'm1', 'owner', '', '', 1)
                """)
        }
    }

    func testFractionalIndexKeepsByteOrder() {
        var keys = [FractionalIndex.between(nil, nil)]
        for _ in 0..<40 { keys.append(FractionalIndex.between(keys.last, nil)) } // append
        for _ in 0..<40 { keys.insert(FractionalIndex.between(nil, keys.first), at: 0) } // prepend
        for _ in 0..<40 { keys.insert(FractionalIndex.between(keys[0], keys[1]), at: 1) } // squeeze between two
        XCTAssertEqual(keys, keys.sorted { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) })
        XCTAssertEqual(Set(keys).count, keys.count)
        XCTAssertFalse(keys.contains { $0.hasSuffix("0") || $0.isEmpty })
    }

    func testOfflineCreateQueuesTheRequestBodyAndAbsorbsEdits() async throws {
        let place = try await store.savePlace(TripID("t1"), id: nil, draft: PlaceDraft(name: "Hồ Xuân Hương", category: .sight),
                                              createdBy: MemberID("m1"))
        var edit = PlaceDraft(editing: place)
        edit.name = "Hồ Xuân Hương (chiều)"
        edit.note = "Đi bộ quanh hồ"
        _ = try await store.savePlace(TripID("t1"), id: place.id, draft: edit, createdBy: MemberID("m1"))

        let rows = try await database.writer.read { try PendingMutation.fetchAll($0) }
        XCTAssertEqual(rows.count, 1) // the edit went into the queued create
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.op, "create")
        let body = try JSONDecoder().decode(Components.Schemas.PlaceCreate.self, from: Data(row.payload.utf8))
        XCTAssertEqual(body.id, place.id.rawValue)
        XCTAssertEqual(body.name, "Hồ Xuân Hương (chiều)")
        XCTAssertEqual(body.note, "Đi bộ quanh hồ")
        XCTAssertNil(body.dayId) // Wishlist
        XCTAssertFalse(body.position.isEmpty)
    }

    func testEditOfASyncedPlaceSendsOnlyChangedFieldsWithItsVersion() async throws {
        try await database.writer.write { try ItineraryLocal.savePlace(Self.place(version: 3, day: "d1", start: "09:00"), force: true, db: $0) }
        try await store.movePlace(PlaceID("p1"), to: nil, startMinute: 9 * 60) // back to the Wishlist, same time

        let fetched = try await database.writer.read { try PendingMutation.fetchOne($0) }
        let row = try XCTUnwrap(fetched)
        XCTAssertEqual(row.op, "update")
        XCTAssertEqual(row.baseVersion, 3)
        XCTAssertEqual(Set(row.payloadObject.keys), ["day_id", "position"])
        XCTAssertTrue(row.payloadObject["day_id"] is NSNull) // explicit null = Wishlist
    }

    func testDeletingAnUnsentPlaceForgetsItAndItsQueue() async throws {
        let place = try await store.savePlace(TripID("t1"), id: nil, draft: PlaceDraft(name: "Chợ đêm"), createdBy: MemberID("m1"))
        try await store.deletePlace(place.id)
        let counts = try await database.writer.read { db in
            (try PendingMutation.fetchCount(db), try PlaceRow.fetchCount(db))
        }
        XCTAssertEqual(counts.0, 0)
        XCTAssertEqual(counts.1, 0)
    }

    func testPendingVoteSurvivesAPullOfThePlaceVotes() async throws {
        try await database.writer.write { try ItineraryLocal.savePlace(Self.place(version: 1, day: nil), force: true, db: $0) }
        try await store.setVote(PlaceID("p1"), member: MemberID("m1"), isOn: true)
        try await store.setVote(PlaceID("p1"), member: MemberID("m1"), isOn: false)
        try await store.setVote(PlaceID("p1"), member: MemberID("m1"), isOn: true)
        // A pull from before the outbox sent: only m2 voted on the server.
        try await database.writer.write { try ItineraryLocal.replaceVotes("p1", [("m2", Date())], db: $0) }

        let (votes, queued) = try await database.writer.read { db in
            (Set(try String.fetchAll(db, sql: "SELECT member_id FROM place_votes WHERE place_id = 'p1'")),
             try PendingMutation.fetchAll(db))
        }
        XCTAssertEqual(votes, ["m1", "m2"])
        XCTAssertEqual(queued.count, 1) // only the last tap is sent
        XCTAssertEqual(queued.first?.payloadObject["on"] as? Bool, true)
    }

    func testOlderPlaceVersionFromAPullIsIgnored() throws {
        try database.writer.write { db in
            try ItineraryLocal.savePlace(Self.place(version: 4, day: "d1", name: "Mới"), force: false, db: db)
            try ItineraryLocal.savePlace(Self.place(version: 3, day: "d1", name: "Cũ"), force: false, db: db)
        }
        XCTAssertEqual(try database.writer.read { try PlaceRow.fetchOne($0, key: "p1")?.name }, "Mới")
    }

    private static func place(version: Int, day: String?, start: String? = nil, name: String = "Hồ") throws -> Components.Schemas.Place {
        let json = """
        {"id":"p1","trip_id":"t1",\(day.map { #""day_id":"\#($0)","# } ?? "")"position":"b","name":"\(name)","kind":"place",
         \(start.map { #""planned_start_time":"\#($0)","# } ?? "")"estimated_costs":[],"category":"sight",
         "from_wishlist":false,"created_by_member_id":"m1","created_at":"2026-11-29T00:00:00Z",
         "updated_at":"2026-11-29T00:00:00Z","version":\(version)}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Components.Schemas.Place.self, from: Data(json.utf8))
    }
}
