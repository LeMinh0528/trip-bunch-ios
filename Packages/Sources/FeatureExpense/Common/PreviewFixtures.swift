import CoreModel
import ExpenseDomain
import Foundation
import ItineraryDomain
import Money
import SettlementDomain
import TripDomain

/// Real domain models for previews (CODING_RULES §4.4): VND + USD amounts, long names, placeholder member.
enum PreviewFixtures {
    static let tripId = TripID("preview-trip")
    static let minh = MemberID("p-m1")
    static let lan = MemberID("p-m2")
    static let phuc = MemberID("p-m3")
    static let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .current

    static func trip(status: TripStatus = .ongoing, owner: Bool = true, archived: Bool = false) -> Trip {
        Trip(
            id: tripId, title: "Đà Lạt cuối tuần", description: "Mang áo ấm", icon: .plane, color: .blue,
            startDate: LocalDate(year: 2026, month: 12, day: 12), endDate: LocalDate(year: 2026, month: 12, day: 14),
            destinationName: "Đà Lạt", timezone: "Asia/Ho_Chi_Minh", baseCurrency: .vnd, status: status,
            archivedAt: archived ? Date() : nil, myMemberId: minh, myRole: owner ? .owner : .participant,
            isFavorite: false, favoritedAt: nil, joinURL: nil, hasExpenses: true, version: 1
        )
    }

    static let members: [TripMember] = [
        TripMember(id: minh, tripId: tripId, userId: UserID("u1"), displayName: "Minh", role: .owner, isMe: true),
        TripMember(id: lan, tripId: tripId, userId: UserID("u2"), displayName: "Lan Nguyễn Thị Phương Thảo", role: .participant),
        TripMember(id: phuc, tripId: tripId, userId: nil, displayName: "Phúc", role: .participant),
    ]

    static func expense(
        _ id: String, _ title: String, _ amount: Money, _ category: ExpenseCategory?, payer: MemberID,
        split: SplitInput, kind: ExpenseKind = .expense, rate: DecimalNumber = DecimalNumber(1),
        status: SyncStatus = .synced, reason: RejectReason? = nil, hour: Int = 19
    ) -> Expense {
        let computed = (try? Split.expense(
            amount: amount.amount, currency: amount.currency, base: .vnd, rate: rate,
            payers: [payer: amount.amount], split: split
        ))
        return Expense(
            id: ExpenseID(id), tripId: tripId, kind: kind, title: title, amount: amount, fxRate: rate,
            fxSource: amount.currency == .vnd ? .sameCurrency : .trip, amountBase: computed?.amountBase ?? 0,
            category: category, spentAt: LocalDate(year: 2026, month: 12, day: 13).startOfDay(in: tz).addingTimeInterval(TimeInterval(hour * 3600)),
            splitMethod: .equal,
            payers: computed?.payers.map { ExpenseShare(memberId: $0.memberId, amount: $0.amount, amountBase: $0.amountBase) } ?? [],
            splits: computed?.splits.map { ExpenseShare(memberId: $0.memberId, amount: $0.amount, amountBase: $0.amountBase) } ?? [],
            note: "Gọi thêm cua", createdBy: payer, syncStatus: status, rejectReason: reason
        )
    }

    static var expenses: [Expense] {
        let all = [minh, lan, phuc]
        return [
            expense("e1", "Ăn tối hải sản", Money(800_000, .vnd), .food, payer: minh, split: .equal(all)),
            expense("e2", "Khách sạn view đồi thông có tên rất dài để kiểm tra cắt chữ", Money(2_400_000, .vnd), .stay,
                    payer: lan, split: .equal(all), hour: 14),
            expense("e3", "Cafe Túi Mơ To", Money(2_500, .usd), .coffee, payer: minh, split: .equal(all),
                    rate: DecimalNumber(25_400), hour: 21),
            expense("e4", "Góp quỹ", Money(500_000, .vnd), nil, payer: lan, split: .equal([minh]), kind: .transfer,
                    status: .pending, hour: 8),
            expense("e5", "Chợ đêm", Money(320_000, .vnd), .food, payer: minh, split: .equal(all),
                    status: .rejected, reason: .tripLocked, hour: 22),
        ]
    }

    static func balances(_ trip: Trip, expenses: [Expense] = expenses, settlements: [Settlement] = []) -> TripBalances {
        ObserveBalancesUseCase.compute(trip: trip, members: members, expenses: expenses, settlements: settlements)
    }

    static var plannedBudget: PlannedBudget {
        let day = TripDay(id: DayID("d2"), tripId: tripId, date: LocalDate(year: 2026, month: 12, day: 13), index: 2, title: "Langbiang")
        let places = [
            Place(id: PlaceID("pl1"), tripId: tripId, dayId: day.id, position: 0, name: "Đỉnh Langbiang", category: .sight,
                  estimatedCosts: [EstimatedCost(label: "Vé vào cổng", amount: Money(30_000, .vnd), type: .perPerson)],
                  createdBy: minh, createdAt: Date()),
            Place(id: PlaceID("pl2"), tripId: tripId, dayId: day.id, position: 1, name: "Thuê xe máy", category: .other,
                  kind: .budgetItem, estimatedCosts: [EstimatedCost(label: nil, amount: Money(400_000, .vnd), type: .total)],
                  createdBy: minh, createdAt: Date()),
        ]
        return BudgetCalculator.plan(days: [day], places: places, base: .vnd, rates: [], activeMembers: 3)
    }
}
