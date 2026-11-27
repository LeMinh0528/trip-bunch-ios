import CoreModel
import CoreModelUI
import DesignSystem
import Foundation
import TripDomain

/// Text pieces of a trip shared by the screens of this feature.
enum TripText {
    /// "12/12 – 14/12", "10/03/2025 – 13/03/2025" (another year, FR-17) or "Chưa có ngày".
    static func dates(_ trip: Trip, now: Date = Date()) -> String {
        DateText.tripRange(trip.startDate, trip.endDate, currentYear: trip.today(now: now).year) ?? tr("trl_no_date")
    }

    /// "12/12 – 14/12 · Đà Lạt".
    static func datesAndDestination(_ trip: Trip) -> String {
        guard let destination = trip.destinationName, !destination.isEmpty else { return dates(trip) }
        return tr("trl_card_dates_destination", ["dates": dates(trip), "destination": destination])
    }

    /// Meta line of a trip card: calendar + dates, pin + destination (DESIGN "Dòng phụ có biểu tượng").
    static func datesMeta(_ trip: Trip) -> [IconMetaLine.Item] {
        var items = [IconMetaLine.Item(icon: Icon.calendar, text: dates(trip))]
        if let destination = trip.destinationName, !destination.isEmpty {
            items.append(IconMetaLine.Item(icon: Icon.pin, text: destination))
        }
        return items
    }

    /// Role item: shield = Trưởng nhóm, person = Thành viên.
    static func roleMeta(_ role: MemberRole) -> IconMetaLine.Item {
        IconMetaLine.Item(icon: role == .owner ? Icon.shield : Icon.user, text: role.label)
    }

    /// Status label of SCR-028; archived wins.
    static func status(_ trip: Trip) -> String {
        trip.isArchived ? tr("trd_status_archived") : trip.status.label
    }

    static func phase(_ trip: Trip, now: Date = Date()) -> String {
        switch trip.phase(now: now) {
        case .ongoing: tr("trl_section_ongoing")
        case .upcoming: tr("trl_section_upcoming")
        case .past: tr("trl_section_past")
        }
    }

    /// SRS-SCR-003-FR-19 chip of an ongoing trip: "Ngày n/N" (trip time zone); no end → "Ngày n"; no start → nil.
    static func dayProgress(_ trip: Trip, now: Date = Date()) -> String? {
        guard let start = trip.startDate else { return nil }
        let day = start.days(until: LocalDate(now, in: trip.timeZone)) + 1
        guard let end = trip.endDate else { return tr("trl_day_only", ["n": "\(day)"]) }
        return tr("trl_day_progress", ["n": "\(day)", "total": "\(start.days(until: end) + 1)"])
    }

    /// "GMT+7 · Giờ Đông Dương" for an IANA id.
    static func timezone(_ identifier: String) -> String {
        guard let zone = TimeZone(identifier: identifier) else { return identifier }
        let offset = zone.localizedName(for: .shortStandard, locale: .current) ?? identifier
        let name = zone.localizedName(for: .generic, locale: .current) ?? identifier
        return tr("trf_timezone_value", ["offset": offset, "name": name])
    }
}
