import CoreModel
import Foundation

/// Shared ids/names for the in-memory sample data, so independent `<D>Data` modules seed consistent rows
/// (wireframes: trips Đà Lạt / Nha Trang…, members Minh, Lan, Phúc, Huy, Trang).
/// ponytail: placeholder seed; delete together with the in-memory stores once API + GRDB land.
public enum PlaceholderSeed {
    public static let me = UserID("user-minh")
    public static let meName = "Minh"
    public static let meEmail = "minh@example.com"
    public static let timezone = "Asia/Ho_Chi_Minh"

    public static var tripTimeZone: TimeZone { TimeZone(identifier: timezone) ?? .current }
    public static var today: LocalDate { LocalDate(Date(), in: tripTimeZone) }

    public enum DaLat {
        public static let trip = TripID("trip-dalat")
        public static let minh = MemberID("dalat-m1")
        public static let lan = MemberID("dalat-m2")
        public static let phuc = MemberID("dalat-m3")
        /// Ongoing: yesterday → tomorrow.
        public static var start: LocalDate { PlaceholderSeed.today.adding(days: -1) }
        public static var end: LocalDate { PlaceholderSeed.today.adding(days: 1) }
        public static let day1 = DayID("dalat-d1")
        public static let day2 = DayID("dalat-d2")
        public static let day3 = DayID("dalat-d3")
    }

    public enum NhaTrang {
        public static let trip = TripID("trip-nhatrang")
        public static let minh = MemberID("nhatrang-m1")
        public static let lan = MemberID("nhatrang-m2")
        public static let huy = MemberID("nhatrang-m3")
        public static let trang = MemberID("nhatrang-m4")
        /// Settling: ended last week.
        public static var start: LocalDate { PlaceholderSeed.today.adding(days: -10) }
        public static var end: LocalDate { PlaceholderSeed.today.adding(days: -7) }
    }

    public enum PhuQuoc {
        public static let trip = TripID("trip-phuquoc")
        public static let minh = MemberID("phuquoc-m1")
        public static let lan = MemberID("phuquoc-m2")
        public static var start: LocalDate { PlaceholderSeed.today.adding(days: 7) }
        public static var end: LocalDate { PlaceholderSeed.today.adding(days: 9) }
    }

    public enum Sapa {
        public static let trip = TripID("trip-sapa")
        public static let minh = MemberID("sapa-m1")
        public static let trang = MemberID("sapa-m2")
        public static var start: LocalDate { PlaceholderSeed.today.adding(days: -260) }
        public static var end: LocalDate { PlaceholderSeed.today.adding(days: -257) }
    }

    /// Instant `days` from today at `hour:minute` in the trip timezone.
    public static func instant(days: Int, hour: Int, minute: Int = 0) -> Date {
        today.adding(days: days).startOfDay(in: tripTimeZone).addingTimeInterval(TimeInterval(hour * 3600 + minute * 60))
    }
}
