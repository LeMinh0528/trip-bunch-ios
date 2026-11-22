import CoreModel
import Foundation
import ItineraryDomain

/// Đà Lạt itinerary of wireframe 04. ponytail: placeholder data.
enum ItinerarySeed {
    typealias DaLat = PlaceholderSeed.DaLat

    static func days() -> [TripID: [TripDay]] {
        [
            DaLat.trip: [
                TripDay(id: DaLat.day1, tripId: DaLat.trip, date: DaLat.start, index: 1, title: "Đến nơi"),
                TripDay(id: DaLat.day2, tripId: DaLat.trip, date: DaLat.start.adding(days: 1), index: 2, title: "Langbiang"),
                TripDay(id: DaLat.day3, tripId: DaLat.trip, date: DaLat.end, index: 3, title: "Về"),
            ],
        ]
    }

    static func places() -> [Place] {
        let vnd = { (amount: Int64) in Money(amount, .vnd) }
        let created = Date().addingTimeInterval(-2 * 86_400)
        func place(
            _ id: String, day: DayID?, position: Int, name: String, category: ExpenseCategory, start: Int? = nil,
            duration: Int? = nil, costs: [EstimatedCost] = [], kind: PlaceKind = .place, by: MemberID = DaLat.minh,
            wishlist: Bool = false, voters: [MemberID] = [], note: String? = nil, address: String? = nil, url: String? = nil
        ) -> Place {
            Place(
                id: PlaceID(id), tripId: DaLat.trip, dayId: day, position: position, name: name, note: note,
                url: url.flatMap(URL.init(string:)), category: category, address: address, kind: kind, startMinute: start,
                durationMinutes: duration, estimatedCosts: costs, fromWishlist: wishlist, createdBy: by, createdAt: created,
                voterIds: voters
            )
        }
        return [
            place("place-dalat-bus", day: DaLat.day1, position: 0, name: "Vé xe khách HN – Đà Lạt", category: .other,
                  costs: [EstimatedCost(label: nil, amount: vnd(225_000), type: .perPerson)], kind: .budgetItem),
            place("place-dalat-homestay", day: DaLat.day1, position: 1, name: "Nhận phòng homestay", category: .stay,
                  start: 14 * 60, duration: 60),
            place("place-dalat-lake", day: DaLat.day1, position: 2, name: "Hồ Xuân Hương", category: .sight,
                  start: 16 * 60, duration: 90),
            place("place-dalat-market", day: DaLat.day1, position: 3, name: "Chợ đêm", category: .food,
                  start: 18 * 60, duration: 120),
            place("place-dalat-hotpot", day: DaLat.day1, position: 4, name: "Lẩu gà lá é", category: .food,
                  start: 18 * 60 + 30, duration: 90,
                  costs: [EstimatedCost(label: "Suất lẩu", amount: vnd(150_000), type: .perPerson)], wishlist: true,
                  voters: [DaLat.lan, DaLat.minh]),
            place("place-dalat-cafe-night", day: DaLat.day1, position: 5, name: "Cafe Túi Mơ To", category: .coffee,
                  start: 19 * 60, duration: 60),
            place("place-dalat-square", day: DaLat.day1, position: 6, name: "Quảng trường Lâm Viên", category: .sight,
                  start: 19 * 60 + 30, duration: 90),
            place("place-dalat-breakfast", day: DaLat.day2, position: 0, name: "Ăn sáng bánh căn", category: .food,
                  start: 7 * 60, duration: 120,
                  costs: [EstimatedCost(label: "Bữa sáng", amount: vnd(20_000), type: .perPerson)]),
            place("place-dalat-peak", day: DaLat.day2, position: 1, name: "Đỉnh Langbiang", category: .sight,
                  start: 9 * 60, duration: 180,
                  costs: [
                      EstimatedCost(label: "Vé vào cổng", amount: vnd(30_000), type: .perPerson),
                      EstimatedCost(label: "Xe jeep lên đỉnh", amount: vnd(45_000), type: .perPerson),
                  ],
                  by: DaLat.lan, wishlist: true, voters: [DaLat.lan, DaLat.minh],
                  note: "Mua vé xe jeep ở cổng.", address: "Lạc Dương, Lâm Đồng", url: "https://langbiang.vn"),
            place("place-dalat-tea", day: DaLat.day2, position: 2, name: "Đồi chè", category: .sight,
                  start: 14 * 60, duration: 120,
                  costs: [EstimatedCost(label: "Vé tham quan", amount: vnd(130_000), type: .perPerson)]),
            place("place-dalat-cafe", day: DaLat.day2, position: 3, name: "Cafe", category: .coffee,
                  start: 14 * 60, duration: 90),
            place("place-dalat-night-food", day: DaLat.day2, position: 4, name: "Chợ đêm", category: .food),
            place("place-dalat-bike", day: DaLat.day2, position: 5, name: "Thuê xe máy", category: .other,
                  costs: [EstimatedCost(label: nil, amount: vnd(400_000), type: .total)], kind: .budgetItem),
            place("place-dalat-specialty", day: DaLat.day3, position: 0, name: "Mua đặc sản", category: .shopping,
                  costs: [EstimatedCost(label: "Mứt, trà, atiso", amount: vnd(1_100_000), type: .total)]),
            place("place-dalat-bus-back", day: DaLat.day3, position: 1, name: "Vé xe khách Đà Lạt – HN", category: .other,
                  costs: [EstimatedCost(label: nil, amount: vnd(225_000), type: .perPerson)], kind: .budgetItem),
            // Wishlist
            place("place-dalat-datanla", day: nil, position: 0, name: "Thác Datanla", category: .sight, duration: 180,
                  wishlist: true, voters: [DaLat.minh]),
            place("place-dalat-cho", day: nil, position: 1, name: "Chợ Đà Lạt", category: .groceries, duration: 60,
                  by: DaLat.lan, wishlist: true),
            place("place-dalat-lau", day: nil, position: 2, name: "Lẩu bò Ba Toa", category: .food, duration: 120,
                  costs: [EstimatedCost(label: "Suất lẩu", amount: vnd(150_000), type: .perPerson)], by: DaLat.lan,
                  wishlist: true, voters: [DaLat.lan, DaLat.minh, DaLat.phuc]),
        ]
    }
}
