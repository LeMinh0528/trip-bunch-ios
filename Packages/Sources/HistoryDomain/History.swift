import CoreModel
import Foundation
import TripDomain

public enum HistoryCategory: String, Sendable, CaseIterable {
    case expense, settlement, trip, member, itinerary, wishlist, prep
}

/// One `history_entries` row mapped for SCR-020 (BACKEND_CONTRACTS §12.6.1): `type` is the sentence key suffix
/// (`his_<type>`), `data` the text placeholders (title, place, member, to, n…), `amounts` / `dates` the placeholders the
/// UI formats itself (money in the viewer's language, dd/MM dates).
public struct HistoryEntry: Identifiable, Sendable, Equatable {
    public let id: HistoryEventID
    public let tripId: TripID
    public let category: HistoryCategory
    public let type: String
    public let actorMemberId: MemberID?
    /// nil ⇒ system.
    public let actorName: String?
    public let data: [String: String]
    public let amounts: [String: Money]
    public let dates: [String: LocalDate]
    public let occurredAt: Date
    public let targetId: String?
    public let isOpenable: Bool

    public init(
        id: HistoryEventID, tripId: TripID, category: HistoryCategory, type: String, actorMemberId: MemberID?,
        actorName: String?, data: [String: String], amounts: [String: Money] = [:], dates: [String: LocalDate] = [:],
        occurredAt: Date, targetId: String?, isOpenable: Bool
    ) {
        self.id = id
        self.tripId = tripId
        self.category = category
        self.type = type
        self.actorMemberId = actorMemberId
        self.actorName = actorName
        self.data = data
        self.amounts = amounts
        self.dates = dates
        self.occurredAt = occurredAt
        self.targetId = targetId
        self.isOpenable = isOpenable
    }
}

public struct HistoryFilter: Sendable, Equatable {
    public var category: HistoryCategory?
    public var actorMemberId: MemberID?
    public init(category: HistoryCategory? = nil, actorMemberId: MemberID? = nil) {
        self.category = category
        self.actorMemberId = actorMemberId
    }
}

public struct HistoryPage: Sendable, Equatable {
    public let entries: [HistoryEntry]
    public let nextCursor: String?
    /// Served from the last cached page while offline.
    public let isStale: Bool
    public init(entries: [HistoryEntry], nextCursor: String?, isStale: Bool) {
        self.entries = entries
        self.nextCursor = nextCursor
        self.isStale = isStale
    }
}

/// Online read with an offline copy of the last page (FR-SYNC-01).
public protocol HistoryRepository: Sendable {
    func loadPage(_ tripId: TripID, filter: HistoryFilter, cursor: String?) async throws -> HistoryPage
    func cachedPage(_ tripId: TripID) async -> HistoryPage?
}

/// A displayed row: one entry, or consecutive itinerary/wishlist actions of one actor within 10 minutes (FR-HIS-08).
public struct HistoryRow: Identifiable, Sendable, Equatable {
    public let entries: [HistoryEntry]
    public var id: HistoryEventID { entries[0].id }
    public var head: HistoryEntry { entries[0] }
    public var isGroup: Bool { entries.count > 1 }
}

public struct HistoryDaySection: Identifiable, Sendable, Equatable {
    public let date: LocalDate
    public let rows: [HistoryRow]
    public var id: LocalDate { date }
}

public struct LoadHistoryUseCase: Sendable {
    private let history: any HistoryRepository
    public init(history: any HistoryRepository) { self.history = history }

    public func callAsFunction(_ tripId: TripID, filter: HistoryFilter, cursor: String?) async throws -> HistoryPage {
        try await history.loadPage(tripId, filter: filter, cursor: cursor)
    }

    public func cached(_ tripId: TripID) async -> HistoryPage? { await history.cachedPage(tripId) }

    /// Newest first, grouped by day in the trip timezone.
    public static func sections(_ entries: [HistoryEntry], timeZone: TimeZone) -> [HistoryDaySection] {
        let sorted = entries.sorted { $0.occurredAt > $1.occurredAt }
        var rows: [HistoryRow] = []
        for entry in sorted {
            if let last = rows.last, canGroup(last.entries[last.entries.count - 1], entry) {
                rows[rows.count - 1] = HistoryRow(entries: last.entries + [entry])
            } else {
                rows.append(HistoryRow(entries: [entry]))
            }
        }
        let byDay = Dictionary(grouping: rows) { LocalDate($0.head.occurredAt, in: timeZone) }
        return byDay.keys.sorted(by: >).map { HistoryDaySection(date: $0, rows: byDay[$0] ?? []) }
    }

    private static func canGroup(_ previous: HistoryEntry, _ entry: HistoryEntry) -> Bool {
        (entry.category == .itinerary || entry.category == .wishlist)
            && entry.type == previous.type
            && entry.actorMemberId == previous.actorMemberId
            && entry.actorMemberId != nil
            && abs(previous.occurredAt.timeIntervalSince(entry.occurredAt)) <= 600
    }
}
