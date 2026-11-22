import CoreModel
import Foundation
import HistoryDomain

/// Sample trip history (wireframe 08). ponytail: placeholder; the real repository pages `listHistory` and caches
/// the last page in LocalDB for offline.
actor InMemoryHistoryStore: HistoryRepository {
    private var lastPage: [TripID: HistoryPage] = [:]

    func loadPage(_ tripId: TripID, filter: HistoryFilter, cursor: String?) async throws -> HistoryPage {
        // TODO(api): listHistory (category, member, cursor, limit)
        await simulatedLatency()
        let entries = Self.seed(tripId).filter { entry in
            (filter.category == nil || entry.category == filter.category)
                && (filter.actorMemberId == nil || entry.actorMemberId == filter.actorMemberId)
        }
        let page = HistoryPage(entries: entries, nextCursor: nil, isStale: false)
        if filter == HistoryFilter() && cursor == nil { lastPage[tripId] = HistoryPage(entries: entries, nextCursor: nil, isStale: true) }
        return page
    }

    func cachedPage(_ tripId: TripID) async -> HistoryPage? { lastPage[tripId] }

    private static func seed(_ tripId: TripID) -> [HistoryEntry] {
        typealias DaLat = PlaceholderSeed.DaLat
        guard tripId == DaLat.trip else { return [] }
        func entry(
            _ id: String, _ category: HistoryCategory, _ type: String, actor: MemberID?, name: String?,
            _ data: [String: String], days: Int, hour: Int, minute: Int, target: String? = nil, openable: Bool = true
        ) -> HistoryEntry {
            HistoryEntry(
                id: HistoryEventID(id), tripId: tripId, category: category, type: type, actorMemberId: actor, actorName: name,
                data: data, occurredAt: PlaceholderSeed.instant(days: days, hour: hour, minute: minute), targetId: target,
                isOpenable: openable
            )
        }
        return [
            entry("h1", .expense, "expense_created", actor: DaLat.minh, name: "Minh",
                  ["title": "Ăn tối hải sản", "amount": "800.000đ"], days: 0, hour: 19, minute: 31, target: "exp-dalat-seafood"),
            entry("h2", .settlement, "settlement_paid", actor: DaLat.lan, name: "Lan",
                  ["amount": "600.000đ", "to": "Minh"], days: 0, hour: 10, minute: 2, openable: false),
            entry("h3", .itinerary, "place_created", actor: DaLat.lan, name: "Lan",
                  ["place": "Đồi chè", "n": "2"], days: 0, hour: 9, minute: 15, target: "place-dalat-tea"),
            entry("h4", .itinerary, "place_created", actor: DaLat.lan, name: "Lan",
                  ["place": "Cafe", "n": "2"], days: 0, hour: 9, minute: 12, target: "place-dalat-cafe"),
            entry("h5", .itinerary, "place_created", actor: DaLat.lan, name: "Lan",
                  ["place": "Đỉnh Langbiang", "n": "2"], days: 0, hour: 9, minute: 10, target: "place-dalat-peak"),
            entry("h6", .member, "member_approved", actor: DaLat.minh, name: "Minh",
                  ["member": "Lan"], days: 0, hour: 8, minute: 10),
            entry("h7", .trip, "trip_started", actor: nil, name: nil, [:], days: -1, hour: 0, minute: 0),
            entry("h8", .wishlist, "wishlist_added", actor: DaLat.lan, name: "Lan",
                  ["place": "Lẩu bò Ba Toa"], days: -2, hour: 21, minute: 40, target: "place-dalat-lau"),
            entry("h9", .expense, "expense_updated", actor: DaLat.minh, name: "Minh",
                  ["title": "Cafe Túi Mơ To", "old": "20 USD", "new": "25 USD"], days: -1, hour: 20, minute: 15, target: "exp-dalat-cafe"),
        ]
    }
}

public func makeHistoryRepository() -> any HistoryRepository { InMemoryHistoryStore() }
