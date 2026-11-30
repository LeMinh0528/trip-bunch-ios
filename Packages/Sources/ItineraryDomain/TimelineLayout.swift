import CoreModel
import Foundation

/// Timeline of one day (SCR-005 §2, FR-MAP-12): blocks in ≤ 3 columns, "+n" overflow, untimed tray, numbering.
public struct DayTimeline: Sendable, Equatable {
    public enum TimeState: Sendable, Equatable { case none, past, live }

    public struct Block: Sendable, Equatable, Identifiable {
        public let place: Place
        /// 1-based order among timed places (by start time).
        public let number: Int
        public let start: Int
        public let end: Int
        public let column: Int
        public let columnCount: Int
        public let durationMissing: Bool
        public let crossesMidnight: Bool
        public let timeState: TimeState
        public var id: PlaceID { place.id }
    }

    public struct Overflow: Sendable, Equatable, Identifiable {
        public let start: Int
        public let end: Int
        /// Hidden blocks counted in "+n".
        public let overflowCount: Int
        /// Every block of the overlapping range (for the sheet), with its number.
        public let places: [(number: Int, place: Place)]
        public var id: Int { start }

        public static func == (lhs: Overflow, rhs: Overflow) -> Bool {
            lhs.start == rhs.start && lhs.end == rhs.end && lhs.places.map { $0.place } == rhs.places.map { $0.place }
        }
    }

    public let blocks: [Block]
    public let overflows: [Overflow]
    public let untimed: [Place]
    public let placeCount: Int
    public let scheduledMinutes: Int
    /// First / last hour to show (whole hours).
    public let windowStart: Int
    public let windowEnd: Int
}

public enum TimelineLayout {
    /// Minutes used to draw a block without duration.
    public static let missingDurationMinutes = 60
    public static let maxColumns = 3

    /// `nowMinute` only when the trip is ongoing and the day is today (live/past colouring).
    public static func layout(_ places: [Place], nowMinute: Int?) -> DayTimeline {
        let stops = places.filter { $0.kind == .place }
        let timed = stops.filter { $0.startMinute != nil }
            .sorted { ($0.startMinute ?? 0, $0.position) < ($1.startMinute ?? 0, $1.position) }
        let numbered = timed.enumerated().map { (number: $0.offset + 1, place: $0.element) }

        var blocks: [DayTimeline.Block] = []
        var overflows: [DayTimeline.Overflow] = []
        for cluster in clusters(numbered) {
            var columnEnds: [Int] = []
            var assigned: [(Int, (number: Int, place: Place))] = []
            for item in cluster {
                let start = item.place.startMinute ?? 0
                if let free = columnEnds.firstIndex(where: { $0 <= start }) {
                    columnEnds[free] = end(of: item.place)
                    assigned.append((free, item))
                } else {
                    columnEnds.append(end(of: item.place))
                    assigned.append((columnEnds.count - 1, item))
                }
            }
            if columnEnds.count <= maxColumns {
                for (column, item) in assigned {
                    blocks.append(block(item, column: column, columnCount: columnEnds.count, nowMinute: nowMinute))
                }
            } else {
                // > 3 overlapping: the 2 earliest in columns 0–1, a "+n" block covering the whole range.
                let visible = cluster.prefix(2)
                for (column, item) in visible.enumerated() {
                    blocks.append(block(item, column: column, columnCount: maxColumns, nowMinute: nowMinute))
                }
                overflows.append(DayTimeline.Overflow(
                    start: cluster.map { $0.place.startMinute ?? 0 }.min() ?? 0,
                    end: cluster.map { end(of: $0.place) }.max() ?? 0,
                    overflowCount: cluster.count - visible.count,
                    places: cluster
                ))
            }
        }

        let starts = timed.compactMap(\.startMinute)
        let ends = timed.map(end(of:))
        // SCR-005: [min(07:00, earliest), max(22:00, latest)] in whole hours.
        let windowStart = min(7, (starts.min() ?? 7 * 60) / 60)
        let windowEnd = min(24, max(22, ((ends.max() ?? 0) + 59) / 60))
        return DayTimeline(
            blocks: blocks,
            overflows: overflows,
            untimed: stops.filter { $0.startMinute == nil }.sorted { $0.position < $1.position },
            placeCount: stops.count,
            scheduledMinutes: timed.reduce(0) { $0 + ($1.durationMinutes ?? 0) },
            windowStart: windowStart,
            windowEnd: max(windowEnd, windowStart + 1)
        )
    }

    /// Where the start-time wheel opens for an item without a start (SCR-007): end of the last timed place of `dayId`
    /// rounded up to 5 min (≤ 23:55); 09:00 for the Wishlist (nil) or a day with nothing timed.
    public static func suggestedStartMinute(_ places: [Place], dayId: DayID?) -> Int {
        let timed = places.filter { dayId != nil && $0.dayId == dayId && $0.kind == .place && $0.startMinute != nil }
        guard let last = timed.max(by: { ($0.startMinute ?? 0, end(of: $0)) < ($1.startMinute ?? 0, end(of: $1)) })
        else { return 9 * 60 }
        return min((end(of: last) + 4) / 5 * 5, 23 * 60 + 55)
    }

    private static func end(of place: Place) -> Int {
        (place.startMinute ?? 0) + (place.durationMinutes ?? missingDurationMinutes)
    }

    /// Connected groups of overlapping intervals, in start order.
    private static func clusters(_ items: [(number: Int, place: Place)]) -> [[(number: Int, place: Place)]] {
        var result: [[(number: Int, place: Place)]] = []
        var current: [(number: Int, place: Place)] = []
        var currentEnd = Int.min
        for item in items {
            let start = item.place.startMinute ?? 0
            if !current.isEmpty && start >= currentEnd {
                result.append(current)
                current = []
                currentEnd = Int.min
            }
            current.append(item)
            currentEnd = max(currentEnd, end(of: item.place))
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    private static func block(
        _ item: (number: Int, place: Place), column: Int, columnCount: Int, nowMinute: Int?
    ) -> DayTimeline.Block {
        let start = item.place.startMinute ?? 0
        let end = end(of: item.place)
        let state: DayTimeline.TimeState = if let now = nowMinute {
            end <= now ? .past : (start <= now ? .live : .none)
        } else {
            .none
        }
        return DayTimeline.Block(
            place: item.place, number: item.number, start: start, end: end, column: column,
            columnCount: columnCount, durationMissing: item.place.durationMinutes == nil,
            crossesMidnight: end > 24 * 60, timeState: state
        )
    }
}

extension DayTimeline {
    /// Every timed place of the day with its number (blocks + those folded into "+n"), in hour-axis order.
    public var timed: [(number: Int, place: Place)] {
        var seen = Set<PlaceID>()
        return (blocks.map { (number: $0.number, place: $0.place) } + overflows.flatMap(\.places))
            .filter { seen.insert($0.place.id).inserted }
            .sorted { $0.number < $1.number }
    }

    /// Overview card lines (FR-MAP-13): timed places by start, then untimed by position; first `limit` shown.
    public func overviewPreview(limit: Int = 3) -> (shown: [(start: Int?, name: String)], more: Int) {
        let all = timed.map { (start: $0.place.startMinute, name: $0.place.name) }
            + untimed.map { (start: Int?.none, name: $0.name) }
        return (Array(all.prefix(limit)), max(0, all.count - limit))
    }
}
