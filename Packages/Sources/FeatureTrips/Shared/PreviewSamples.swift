import CoreModel
import Foundation
import TripDomain

/// Sample domain models for previews of this feature.
enum PreviewSamples {
    static let today = LocalDate(Date(), in: .current)

    static func trip(
        _ id: String, _ title: String, icon: TripIconKey = .plane, color: TripColorKey = .blue, start: Int? = -1,
        end: Int? = 1, status: TripStatus = .ongoing, role: MemberRole = .owner, favorite: Bool = false,
        archived: Bool = false, hasExpenses: Bool = true
    ) -> Trip {
        Trip(
            id: TripID(id), title: title, description: "Tập trung 6h sáng ở bến xe.", icon: icon, color: color,
            startDate: start.map { today.adding(days: $0) }, endDate: end.map { today.adding(days: $0) },
            destinationName: title, timezone: TimeZone.current.identifier, baseCurrency: .vnd, status: status,
            archivedAt: archived ? Date() : nil, myMemberId: MemberID("\(id)-me"), myRole: role, isFavorite: favorite,
            favoritedAt: favorite ? Date() : nil, joinURL: URL(string: "https://tripbunchapp.com/i/k3P9xQ2mZ7vT1bW4nR8yLq"),
            hasExpenses: hasExpenses, version: 1
        )
    }

    static let dalat = trip("dalat", "Đà Lạt cuối tuần")
    static let phuQuoc = trip("pq", "Phú Quốc", icon: .beach, color: .orange, start: 7, end: 9, status: .planning,
                              role: .participant, favorite: true, hasExpenses: false)
    static let nhaTrang = trip("nt", "Nha Trang", icon: .beach, color: .orange, start: -10, end: -7, status: .settling,
                               role: .participant)
    static let sapa = trip("sapa", "Sapa 2025 — một chuyến đi có tên rất dài để thử xuống dòng", icon: .mountain,
                           color: .green, start: -260, end: -257, status: .settled, role: .participant, favorite: true, archived: true)
    static let all = [dalat, phuQuoc, nhaTrang, sapa]

    static let members = [
        TripMember(id: MemberID("dalat-me"), tripId: dalat.id, userId: UserID("u1"), displayName: "Minh", role: .owner, isMe: true),
        TripMember(id: MemberID("m2"), tripId: dalat.id, userId: UserID("u2"), displayName: "Lan", role: .participant),
        TripMember(id: MemberID("m3"), tripId: dalat.id, userId: nil, displayName: "Phúc", role: .participant),
    ]

    static let rates = [
        FxRate(currency: .usd, rateToBase: DecimalNumber(25_400), reference: DecimalNumber(25_380)),
        FxRate(currency: "THB", rateToBase: DecimalNumber(720), reference: DecimalNumber(718)),
    ]
}
