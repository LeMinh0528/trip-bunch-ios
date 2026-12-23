import CoreModel
import CoreModelUI
import DesignSystem
import Foundation
import TripDomain

/// Text pieces of a trip shared by the screens of this feature.
enum TripText {
    /// INVALID_TRANSITION body: "{actor} đã {change} ngay trước bạn…" when the server names who changed the status
    /// (`actor_display_name`, `to_status`), else the anonymous sentence. `attempted` tells "mở lại" from "bắt đầu".
    static func changedElsewhere(_ error: AppError, attempted: TripTransition?) -> String {
        let change: String? = switch error.details["to_status"] {
        case "settling", "settled": "err_trip_change_ended"
        case "ongoing": attempted == .reopen ? "err_trip_change_reopened" : "err_trip_change_started"
        default: nil
        }
        guard let actor = error.details["actor_display_name"], !actor.isEmpty, let change else {
            return tr("err_trip_changed_unknown")
        }
        return tr("err_trip_changed_by", ["actor": actor, "change": tr(change)])
    }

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

    /// Trip status chip of the hero (SCR-028): Sắp tới / Đang diễn ra / Đang tính tiền / Đã xong; archived wins.
    static func statusChip(_ trip: Trip) -> TripStatusChip {
        if trip.isArchived { return TripStatusChip(status(trip), kind: .arc) }
        let kind: TripStatusChip.Kind = switch trip.status {
        case .planning: .up
        case .ongoing: .go
        case .settling: .calc
        case .settled: .arc
        }
        return TripStatusChip(status(trip), kind: kind)
    }

    /// Status chip of a favourite card (SCR-003): the trip's phase; archived wins.
    static func phaseChip(_ trip: Trip, now: Date = Date()) -> TripStatusChip {
        if trip.isArchived { return TripStatusChip(tr("trl_tab_archived"), kind: .arc) }
        let kind: TripStatusChip.Kind = switch trip.phase(now: now) {
        case .ongoing: .go
        case .upcoming: .up
        case .past: .arc
        }
        return TripStatusChip(phase(trip, now: now), kind: kind)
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
