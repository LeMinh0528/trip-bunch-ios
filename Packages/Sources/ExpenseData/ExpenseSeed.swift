import CoreModel
import ExpenseDomain
import Foundation
import Money

/// Expenses of wireframe 05. ponytail: placeholder data computed with the real `Money` split so balances add up.
enum ExpenseSeed {
    typealias Seed = PlaceholderSeed

    struct TripInfo {
        let title: String
        let icon: TripIconKey
        let color: TripColorKey
        let destination: String
        let start: LocalDate
        let end: LocalDate
        let me: MemberID
        let isFavorite: Bool
    }

    /// What `GET /me/stats` would return per trip (the server knows trips; this module does not).
    static var trips: [TripID: TripInfo] {
        [
            Seed.DaLat.trip: TripInfo(title: "Đà Lạt cuối tuần", icon: .plane, color: .blue, destination: "Đà Lạt",
                                      start: Seed.DaLat.start, end: Seed.DaLat.end, me: Seed.DaLat.minh, isFavorite: false),
            Seed.NhaTrang.trip: TripInfo(title: "Nha Trang", icon: .beach, color: .orange, destination: "Nha Trang",
                                         start: Seed.NhaTrang.start, end: Seed.NhaTrang.end, me: Seed.NhaTrang.minh, isFavorite: false),
            Seed.Sapa.trip: TripInfo(title: "Sapa 2025", icon: .mountain, color: .green, destination: "Sapa",
                                     start: Seed.Sapa.start, end: Seed.Sapa.end, me: Seed.Sapa.minh, isFavorite: true),
        ]
    }

    /// Member names for server-side stats (SCR-013 "Theo người").
    static let names: [MemberID: String] = [
        Seed.DaLat.minh: "Minh", Seed.DaLat.lan: "Lan", Seed.DaLat.phuc: "Phúc",
        Seed.NhaTrang.minh: "Minh", Seed.NhaTrang.lan: "Lan", Seed.NhaTrang.huy: "Huy", Seed.NhaTrang.trang: "Trang",
        Seed.Sapa.minh: "Minh", Seed.Sapa.trang: "Trang",
    ]

    static func expenses() -> [Expense] {
        let dalat = [Seed.DaLat.minh, Seed.DaLat.lan, Seed.DaLat.phuc]
        let nhaTrang = [Seed.NhaTrang.minh, Seed.NhaTrang.lan, Seed.NhaTrang.huy, Seed.NhaTrang.trang]
        return [
            make("exp-dalat-seafood", Seed.DaLat.trip, "Ăn tối hải sản", Money(800_000, .vnd), .food,
                 at: Seed.instant(days: 0, hour: 19, minute: 30), payer: Seed.DaLat.minh, split: .equal(dalat), note: "Gọi thêm cua"),
            make("exp-dalat-hotel", Seed.DaLat.trip, "Khách sạn", Money(2_400_000, .vnd), .stay,
                 at: Seed.instant(days: -1, hour: 14), payer: Seed.DaLat.lan, split: .equal(dalat)),
            make("exp-dalat-bus", Seed.DaLat.trip, "Vé xe", Money(1_000_000, .vnd), .transport,
                 at: Seed.instant(days: -1, hour: 6), payer: Seed.DaLat.minh, split: .equal(dalat)),
            make("exp-dalat-cafe", Seed.DaLat.trip, "Cafe Túi Mơ To", Money(2_500, .usd), .coffee,
                 at: Seed.instant(days: -1, hour: 20), payer: Seed.DaLat.minh, split: .equal(dalat),
                 rate: DecimalNumber(25_400), fxSource: .trip),
            make("exp-dalat-fund", Seed.DaLat.trip, "Góp quỹ", Money(500_000, .vnd), nil,
                 at: Seed.instant(days: 0, hour: 8), payer: Seed.DaLat.lan, split: .equal([Seed.DaLat.minh]), kind: .transfer,
                 createdBy: Seed.DaLat.lan),
            make("exp-dalat-night-market", Seed.DaLat.trip, "Chợ đêm", Money(320_000, .vnd), .food,
                 at: Seed.instant(days: -1, hour: 21), payer: Seed.DaLat.minh, split: .equal(dalat)),
            make("exp-dalat-taxi", Seed.DaLat.trip, "Taxi về khách sạn", Money(150_000, .vnd), .transport,
                 at: Seed.instant(days: 0, hour: 22), payer: Seed.DaLat.minh, split: .equal(dalat)),
            make("exp-nhatrang-hotel", Seed.NhaTrang.trip, "Khách sạn", Money(2_400_000, .vnd), .stay,
                 at: Seed.instant(days: -10, hour: 14), payer: Seed.NhaTrang.minh, split: .equal(nhaTrang),
                 createdBy: Seed.NhaTrang.minh),
            make("exp-nhatrang-diving", Seed.NhaTrang.trip, "Lặn biển Hòn Mun", Money(1_400_000, .vnd), .activity,
                 at: Seed.instant(days: -9, hour: 9), payer: Seed.NhaTrang.minh,
                 split: .equal([Seed.NhaTrang.minh, Seed.NhaTrang.trang]), createdBy: Seed.NhaTrang.minh),
            make("exp-nhatrang-party", Seed.NhaTrang.trip, "Tiệc sinh nhật", Money(700_000, .vnd), .food,
                 at: Seed.instant(days: -8, hour: 19), payer: Seed.NhaTrang.minh, split: .equal([Seed.NhaTrang.minh]),
                 createdBy: Seed.NhaTrang.minh),
            make("exp-sapa-homestay", Seed.Sapa.trip, "Homestay", Money(1_200_000, .vnd), .stay,
                 at: Seed.instant(days: -259, hour: 15), payer: Seed.Sapa.trang, split: .equal([Seed.Sapa.minh, Seed.Sapa.trang]),
                 createdBy: Seed.Sapa.trang),
        ].compactMap { $0 }
    }

    private static func make(
        _ id: String, _ trip: TripID, _ title: String, _ amount: Money, _ category: ExpenseCategory?, at spentAt: Date,
        payer: MemberID, split: SplitInput, kind: ExpenseKind = .expense, rate: DecimalNumber = DecimalNumber(1),
        fxSource: FxSource = .sameCurrency, note: String? = nil, createdBy: MemberID? = nil
    ) -> Expense? {
        guard let computed = try? Split.expense(
            amount: amount.amount, currency: amount.currency, base: .vnd, rate: rate,
            payers: [payer: amount.amount], split: split
        ) else { return nil }
        return Expense(
            id: ExpenseID(id), tripId: trip, kind: kind, title: title, amount: amount, fxRate: rate, fxSource: fxSource,
            amountBase: computed.amountBase, category: category, spentAt: spentAt, splitMethod: .equal,
            payers: computed.payers.map { ExpenseShare(memberId: $0.memberId, amount: $0.amount, amountBase: $0.amountBase) },
            splits: computed.splits.map { ExpenseShare(memberId: $0.memberId, amount: $0.amount, amountBase: $0.amountBase) },
            note: note, createdBy: createdBy ?? payer
        )
    }

    static let referenceRates: [String: DecimalNumber] = [
        "USD": DecimalNumber(25_380), "EUR": DecimalNumber(27_450), "THB": DecimalNumber(718),
        "JPY": DecimalNumber(mantissa: 16_666_666_667, scale: 8), "KRW": DecimalNumber(mantissa: 1_850, scale: 2),
    ]
}
