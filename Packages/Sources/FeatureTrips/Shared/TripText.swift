import CoreModel
import CoreModelUI
import DesignSystem
import Foundation
import TripDomain

/// Text pieces of a trip shared by the screens of this feature.
enum TripText {
    /// "12/12 – 14/12" or "Chưa có ngày".
    static func dates(_ trip: Trip) -> String {
        DateText.range(trip.startDate, trip.endDate) ?? tr("trl_no_date")
    }

    /// "12/12 – 14/12 · Đà Lạt".
    static func datesAndDestination(_ trip: Trip) -> String {
        guard let destination = trip.destinationName, !destination.isEmpty else { return dates(trip) }
        return tr("trl_card_dates_destination", ["dates": dates(trip), "destination": destination])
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

    /// "GMT+7 · Giờ Đông Dương" for an IANA id.
    static func timezone(_ identifier: String) -> String {
        guard let zone = TimeZone(identifier: identifier) else { return identifier }
        let offset = zone.localizedName(for: .shortStandard, locale: .current) ?? identifier
        let name = zone.localizedName(for: .generic, locale: .current) ?? identifier
        return tr("trf_timezone_value", ["offset": offset, "name": name])
    }
}
