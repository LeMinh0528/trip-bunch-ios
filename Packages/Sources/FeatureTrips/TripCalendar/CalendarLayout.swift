import CoreModel
import Foundation
import TripDomain

struct CalendarMonth: Hashable {
    let year: Int
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    init(containing date: LocalDate) { self.init(year: date.year, month: date.month) }

    var firstDay: LocalDate { LocalDate(year: year, month: month, day: 1) }
    var lastDay: LocalDate { shifted(by: 1).firstDay.adding(days: -1) }

    func shifted(by months: Int) -> CalendarMonth {
        let index = year * 12 + (month - 1) + months
        return CalendarMonth(year: index / 12, month: index % 12 + 1)
    }

    func contains(_ date: LocalDate) -> Bool { date.year == year && date.month == month }
}

/// A trip band cut to one week row (FR-TRIP-13): only the first piece carries icon + title.
struct CalendarSegment: Identifiable, Equatable {
    let trip: Trip
    let startColumn: Int
    let endColumn: Int
    let lane: Int
    let showsLabel: Bool
    let isPast: Bool
    var id: String { "\(trip.id.rawValue)-\(startColumn)" }
}

struct CalendarWeek: Identifiable, Equatable {
    let days: [LocalDate]
    /// Bands in lanes 0…2.
    let segments: [CalendarSegment]
    /// Column → number of bands hidden behind "+n".
    let overflow: [Int: Int]
    var id: LocalDate { days[0] }

    /// Titles of the trips covering `column` (the day's accessibility label).
    func tripTitles(at column: Int) -> [String] {
        segments.filter { $0.startColumn <= column && column <= $0.endColumn }.map(\.trip.title)
    }
}

enum CalendarLayout {
    static let maxLanes = 3
    private static let utc = TimeZone(identifier: "UTC") ?? .current

    /// Week rows covering `month`, starting on `firstWeekday` (1 = Sunday … 7 = Saturday, device setting).
    static func weeks(month: CalendarMonth, firstWeekday: Int, trips: [Trip], now: Date) -> [CalendarWeek] {
        let start = month.firstDay.adding(days: -offset(of: month.firstDay, firstWeekday: firstWeekday))
        var weeks: [CalendarWeek] = []
        var weekStart = start
        let bands = trips.filter { !$0.isArchived }
            .compactMap { trip in trip.calendarRange(now: now).map { (trip: trip, range: $0) } }
            .sorted { ($0.range.lowerBound, $0.trip.title) < ($1.range.lowerBound, $1.trip.title) }
        repeat {
            let days = (0..<7).map { weekStart.adding(days: $0) }
            weeks.append(week(days, bands: bands, now: now))
            weekStart = weekStart.adding(days: 7)
        } while weekStart <= month.lastDay
        return weeks
    }

    /// Short weekday titles in grid order.
    static func weekdayStarts(firstWeekday: Int, month: CalendarMonth) -> [LocalDate] {
        let start = month.firstDay.adding(days: -offset(of: month.firstDay, firstWeekday: firstWeekday))
        return (0..<7).map { start.adding(days: $0) }
    }

    private static func offset(of date: LocalDate, firstWeekday: Int) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let weekday = calendar.component(.weekday, from: date.startOfDay(in: utc))
        return (weekday - firstWeekday + 7) % 7
    }

    private static func week(_ days: [LocalDate], bands: [(trip: Trip, range: ClosedRange<LocalDate>)], now: Date) -> CalendarWeek {
        guard let first = days.first, let last = days.last else { return CalendarWeek(days: days, segments: [], overflow: [:]) }
        var laneEnds: [Int] = []
        var segments: [CalendarSegment] = []
        var overflow: [Int: Int] = [:]
        for band in bands where band.range.lowerBound <= last && band.range.upperBound >= first {
            let from = max(band.range.lowerBound, first)
            let to = min(band.range.upperBound, last)
            let startColumn = first.days(until: from)
            let endColumn = first.days(until: to)
            if let lane = laneEnds.firstIndex(where: { $0 < startColumn }) ?? (laneEnds.count < maxLanes ? laneEnds.count : nil) {
                if lane == laneEnds.count { laneEnds.append(endColumn) } else { laneEnds[lane] = endColumn }
                segments.append(CalendarSegment(
                    trip: band.trip, startColumn: startColumn, endColumn: endColumn, lane: lane,
                    showsLabel: from == band.range.lowerBound, isPast: band.trip.phase(now: now) == .past
                ))
            } else {
                for column in startColumn...endColumn { overflow[column, default: 0] += 1 }
            }
        }
        return CalendarWeek(days: days, segments: segments, overflow: overflow)
    }
}
