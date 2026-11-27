import CoreModel
import Foundation
import TripDomain

/// Sample rows of the wireframes. ponytail: placeholder data, removed with the in-memory store.
enum TripSeed {
    typealias Seed = PlaceholderSeed

    static func trips(webBaseURL: URL) -> [Trip] {
        let link = { (token: String) in webBaseURL.appending(path: "i/\(token)") }
        return [
            Trip(
                id: Seed.DaLat.trip, title: "Đà Lạt cuối tuần", description: "Tập trung 6h sáng ở bến xe Miền Đông. Mang áo ấm!",
                icon: .plane, color: .blue, startDate: Seed.DaLat.start, endDate: Seed.DaLat.end, destinationName: "Đà Lạt",
                timezone: Seed.timezone, baseCurrency: .vnd, status: .ongoing, archivedAt: nil, myMemberId: Seed.DaLat.minh,
                myRole: .owner, isFavorite: false, favoritedAt: nil, joinURL: link("k3P9xQ2mZ7vT1bW4nR8yLq"),
                hasExpenses: true, version: 3
            ),
            Trip(
                id: Seed.PhuQuoc.trip, title: "Phú Quốc", description: "Đặt vé máy bay trước 1/12.",
                icon: .beach, color: .orange, startDate: Seed.PhuQuoc.start, endDate: Seed.PhuQuoc.end, destinationName: "Phú Quốc",
                timezone: Seed.timezone, baseCurrency: .vnd, status: .planning, archivedAt: nil, myMemberId: Seed.PhuQuoc.minh,
                myRole: .participant, isFavorite: true, favoritedAt: Date().addingTimeInterval(-86_400), joinURL: nil,
                hasExpenses: false, version: 1
            ),
            Trip(
                id: Seed.NhaTrang.trip, title: "Nha Trang", description: "Lặn biển Hòn Mun ngày 2.",
                icon: .beach, color: .orange, startDate: Seed.NhaTrang.start, endDate: Seed.NhaTrang.end, destinationName: "Nha Trang",
                timezone: Seed.timezone, baseCurrency: .vnd, status: .settling, archivedAt: nil, myMemberId: Seed.NhaTrang.minh,
                myRole: .participant, isFavorite: false, favoritedAt: nil, joinURL: link("nT7rAnG2026xYz"),
                hasExpenses: true, version: 5
            ),
            Trip(
                id: Seed.Sapa.trip, title: "Sapa 2025", description: "Leo Fansipan.",
                icon: .mountain, color: .green, startDate: Seed.Sapa.start, endDate: Seed.Sapa.end, destinationName: "Sapa",
                timezone: Seed.timezone, baseCurrency: .vnd, status: .settled, archivedAt: Date().addingTimeInterval(-7 * 86_400),
                myMemberId: Seed.Sapa.minh, myRole: .participant, isFavorite: true, favoritedAt: Date().addingTimeInterval(-30 * 86_400),
                joinURL: nil, hasExpenses: true, version: 9
            ),
        ]
    }

    static func members() -> [TripID: [TripMember]] {
        let claimed = Date().addingTimeInterval(-5 * 86_400)
        return [
            Seed.DaLat.trip: [
                TripMember(id: Seed.DaLat.minh, tripId: Seed.DaLat.trip, userId: Seed.me, displayName: "Minh", role: .owner, isMe: true),
                TripMember(id: Seed.DaLat.lan, tripId: Seed.DaLat.trip, userId: UserID("user-lan"), displayName: "Lan",
                           role: .participant, claimedAt: claimed),
                TripMember(id: Seed.DaLat.phuc, tripId: Seed.DaLat.trip, userId: nil, displayName: "Phúc", role: .participant),
            ],
            Seed.PhuQuoc.trip: [
                TripMember(id: Seed.PhuQuoc.minh, tripId: Seed.PhuQuoc.trip, userId: Seed.me, displayName: "Minh", role: .participant, isMe: true),
                TripMember(id: Seed.PhuQuoc.lan, tripId: Seed.PhuQuoc.trip, userId: UserID("user-lan"), displayName: "Lan", role: .owner),
            ],
            Seed.NhaTrang.trip: [
                TripMember(id: Seed.NhaTrang.minh, tripId: Seed.NhaTrang.trip, userId: Seed.me, displayName: "Minh", role: .participant, isMe: true),
                TripMember(id: Seed.NhaTrang.lan, tripId: Seed.NhaTrang.trip, userId: UserID("user-lan"), displayName: "Lan", role: .participant),
                TripMember(id: Seed.NhaTrang.huy, tripId: Seed.NhaTrang.trip, userId: UserID("user-huy"), displayName: "Huy", role: .owner),
                TripMember(id: Seed.NhaTrang.trang, tripId: Seed.NhaTrang.trip, userId: UserID("user-trang"), displayName: "Trang", role: .participant),
            ],
            Seed.Sapa.trip: [
                TripMember(id: Seed.Sapa.minh, tripId: Seed.Sapa.trip, userId: Seed.me, displayName: "Minh", role: .participant, isMe: true),
                TripMember(id: Seed.Sapa.trang, tripId: Seed.Sapa.trip, userId: UserID("user-trang"), displayName: "Trang", role: .owner),
            ],
        ]
    }

    static func joinRequests() -> [JoinRequest] {
        [
            JoinRequest(
                id: JoinRequestID("req-trang"), tripId: Seed.DaLat.trip, requesterName: "Trang Nguyễn",
                claimMemberId: Seed.DaLat.phuc, claimName: "Phúc", newDisplayName: nil,
                createdAt: Date().addingTimeInterval(-300), status: .pending
            ),
            JoinRequest(
                id: JoinRequestID("req-huy"), tripId: Seed.DaLat.trip, requesterName: "Huy Trần",
                claimMemberId: nil, claimName: nil, newDisplayName: "Huy",
                createdAt: Date().addingTimeInterval(-3_600), status: .pending
            ),
        ]
    }

    static func fxRates() -> [TripID: [FxRate]] {
        [
            Seed.DaLat.trip: [
                FxRate(currency: .usd, rateToBase: DecimalNumber(25_400), reference: DecimalNumber(25_380)),
                FxRate(currency: "THB", rateToBase: DecimalNumber(720), reference: DecimalNumber(718)),
            ],
        ]
    }

    /// Invite of a trip the user is not in yet (SCR-016). Token "expired…" → 410.
    static let previewToken = "hoiAn2026InviteToken01"

    static func preview(token: String) -> JoinPreview {
        let trip = TripID("trip-hoian")
        return JoinPreview(
            token: token, tripId: trip, tripTitle: "Hội An", icon: .city, color: .purple,
            startDate: Seed.today.adding(days: 20), endDate: Seed.today.adding(days: 22), ownerName: "Trang",
            memberNames: ["Trang", "Lan", "Phúc"],
            unclaimedPlaceholders: [
                TripMember(id: MemberID("hoian-m2"), tripId: trip, userId: nil, displayName: "Lan", role: .participant),
                TripMember(id: MemberID("hoian-m3"), tripId: trip, userId: nil, displayName: "Phúc", role: .participant),
            ],
            myRequest: nil, alreadyMember: false
        )
    }
}
