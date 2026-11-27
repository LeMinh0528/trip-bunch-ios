import CoreModel
import Foundation
import ItineraryDomain
import TripDomain

/// Sample domain models for #Preview (built with the real domain types and use case).
enum PreviewData {
    static let tripId = TripID("preview-trip")
    static let minh = MemberID("p-m1")
    static let lan = MemberID("p-m2")
    static let phuc = MemberID("p-m3")
    static let day1 = DayID("p-d1")
    static let day2 = DayID("p-d2")
    static let day3 = DayID("p-d3")
    static let today = LocalDate(Date(), in: TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .current)

    static func trip(role: MemberRole = .owner, status: TripStatus = .ongoing, hasDates: Bool = true, archived: Bool = false) -> Trip {
        Trip(
            id: tripId, title: "Đà Lạt cuối tuần", description: "Mang áo ấm", icon: .plane, color: .blue,
            startDate: hasDates ? today.adding(days: -1) : nil, endDate: hasDates ? today.adding(days: 1) : nil,
            destinationName: "Đà Lạt", timezone: "Asia/Ho_Chi_Minh", baseCurrency: .vnd, status: status,
            archivedAt: archived ? Date() : nil, myMemberId: minh, myRole: role, isFavorite: false, favoritedAt: nil,
            joinURL: nil, hasExpenses: true, version: 1
        )
    }

    static let members = [
        TripMember(id: minh, tripId: tripId, userId: UserID("u1"), displayName: "Minh", role: .owner, isMe: true),
        TripMember(id: lan, tripId: tripId, userId: UserID("u2"), displayName: "Lan", role: .participant),
        TripMember(id: phuc, tripId: tripId, userId: nil, displayName: "Phúc Nguyễn Hoàng Long", role: .participant),
    ]

    static let days = [
        TripDay(id: day1, tripId: tripId, date: today.adding(days: -1), index: 1),
        TripDay(id: day2, tripId: tripId, date: today, index: 2),
        TripDay(id: day3, tripId: tripId, date: today.adding(days: 1), index: 3),
    ]

    static let rates = [FxRate(currency: .usd, rateToBase: DecimalNumber(25_400))]

    static func place(
        _ id: String, day: DayID?, name: String, category: ExpenseCategory = .sight, start: Int? = nil, duration: Int? = nil,
        costs: [EstimatedCost] = [], kind: PlaceKind = .place, by: MemberID = minh, voters: [MemberID] = [],
        sync: SyncStatus = .synced
    ) -> Place {
        Place(
            id: PlaceID(id), tripId: tripId, dayId: day, position: 0, name: name, note: "Mua vé xe jeep ở cổng.",
            url: URL(string: "https://langbiang.vn"), category: category, address: "Lạc Dương, Lâm Đồng", kind: kind,
            startMinute: start, durationMinutes: duration, estimatedCosts: costs, fromWishlist: !voters.isEmpty, createdBy: by,
            createdAt: Date().addingTimeInterval(-86_400), voterIds: voters, syncStatus: sync
        )
    }

    static func vnd(_ amount: Int64) -> Money { Money(amount, .vnd) }

    static let places: [Place] = [
        place("a", day: day2, name: "Ăn sáng bánh căn", category: .food, start: 420, duration: 120,
              costs: [EstimatedCost(label: "Bữa sáng", amount: vnd(20_000), type: .perPerson)]),
        place("b", day: day2, name: "Đỉnh Langbiang", start: 540, duration: 180,
              costs: [EstimatedCost(label: "Vé vào cổng", amount: vnd(30_000), type: .perPerson),
                      EstimatedCost(label: "Xe jeep lên đỉnh", amount: vnd(45_000), type: .perPerson)],
              by: lan, voters: [lan, minh], sync: .pending),
        place("c", day: day2, name: "Đồi chè Cầu Đất có tên rất dài để thử xuống dòng", start: 840, duration: 120),
        place("d", day: day2, name: "Cafe", category: .coffee, start: 840, duration: 90),
        place("e", day: day2, name: "Chợ đêm", category: .food),
        place("f", day: day1, name: "Chợ đêm", category: .food, start: 1080, duration: 120),
        place("g", day: day1, name: "Lẩu gà lá é", category: .food, start: 1110, duration: 90),
        place("h", day: day1, name: "Cafe Túi Mơ To", category: .coffee, start: 1140, duration: 60),
        place("i", day: day1, name: "Quảng trường Lâm Viên", start: 1170, duration: 90),
        place("j", day: day2, name: "Thuê xe máy", category: .other,
              costs: [EstimatedCost(label: nil, amount: vnd(400_000), type: .total)], kind: .budgetItem),
        place("w1", day: nil, name: "Thác Datanla", duration: 180, voters: [minh]),
        place("w2", day: nil, name: "Lẩu bò Ba Toa", category: .food, start: 1080, duration: 120,
              costs: [EstimatedCost(label: "Suất lẩu", amount: Money(600, .usd), type: .perPerson)], by: lan,
              voters: [lan, minh, phuc]),
    ]

    static func snapshot(
        role: MemberRole = .owner, status: TripStatus = .ongoing, hasDates: Bool = true, archived: Bool = false,
        places: [Place] = places
    ) -> ItinerarySnapshot {
        let overview = ObserveItineraryUseCase.build(
            trip: trip(role: role, status: status, hasDates: hasDates, archived: archived), members: members, rates: rates,
            days: hasDates ? days : [], places: places, now: Date()
        )
        return ItinerarySnapshot(overview: overview, places: places, members: members, rates: rates)
    }

    static func overview(status: TripStatus) -> ItineraryOverview { snapshot(status: status).overview }

    static var dayOptions: [DayPickerSheet.Option] {
        overview(status: .planning).days.map { DayPickerSheet.Option(day: $0.day, placeCount: $0.timeline.placeCount) }
    }
}
