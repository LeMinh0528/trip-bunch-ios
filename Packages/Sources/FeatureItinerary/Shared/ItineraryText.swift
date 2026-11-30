import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain

/// Display strings shared by the itinerary screens.
enum ItineraryText {
    /// "2 giờ", "1 giờ 30 phút", "45 phút" (zero parts dropped, CODING_RULES §6.1).
    static func duration(_ minutes: Int) -> String {
        let hours = minutes / 60, rest = minutes % 60
        if hours == 0 { return tr("iti_duration_minutes", ["m": String(rest)]) }
        if rest == 0 { return tr("iti_duration_hours", ["h": String(hours)]) }
        return tr("iti_duration_hours_minutes", ["h": String(hours), "m": String(rest)])
    }

    /// "Ngày n" (days have no title in the product).
    static func dayTitle(_ day: TripDay) -> String {
        tr("iti_day_label", ["n": String(day.index)])
    }

    /// "Ngày 2 · T7 13/12".
    static func dayRow(_ day: TripDay) -> String {
        tr("iti_trip_day_row", [
            "n": String(day.index), "weekday": DateText.weekdayShort(day.date), "date": DateText.dayMonth(day.date),
        ])
    }

    static func dot(_ a: String, _ b: String) -> String { tr("common_dot_join", ["a": a, "b": b]) }

    /// "a · b · c".
    static func dotted(_ parts: [String]) -> String {
        guard let first = parts.first else { return "" }
        return parts.dropFirst().reduce(first) { dot($0, $1) }
    }

    static func money(_ amount: Int64, _ currency: CurrencyCode) -> String { MoneyFormat.string(Money(amount, currency)) }
}

extension ItineraryText {
    /// E3 copy for a failed write; lock / permission rejections use the shared E4 sentence.
    static func writeError(_ error: Error, what: String) -> String {
        switch (error as? AppError)?.code {
        case .tripLocked, .forbidden: tr("err_trip_locked_body")
        default: ErrorText.e3(what, error: error)
        }
    }
}
