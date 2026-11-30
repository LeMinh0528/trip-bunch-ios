import CoreModel
import ExpenseDomain
import Foundation
import ItineraryDomain
import TripDomain
import XCTest

/// Domain calculators / permissions the screens read precomputed (CODING_RULES: no money math in views).
final class DomainRulesTests: XCTestCase {
    private let tripId = TripID("t")
    private let me = MemberID("m1")

    private func trip(status: TripStatus = .ongoing, owner: Bool = true, archived: Bool = false) -> Trip {
        Trip(
            id: tripId, title: "Đà Lạt", description: "", icon: .plane, color: .blue,
            startDate: LocalDate(year: 2026, month: 12, day: 12), endDate: LocalDate(year: 2026, month: 12, day: 13),
            destinationName: nil, timezone: "Asia/Ho_Chi_Minh", baseCurrency: .vnd, status: status,
            archivedAt: archived ? Date() : nil, myMemberId: me, myRole: owner ? .owner : .participant,
            isFavorite: false, favoritedAt: nil, joinURL: nil, hasExpenses: false, version: 1
        )
    }

    private func place(_ id: String, day: DayID?, kind: PlaceKind = .place, costs: [EstimatedCost]) -> Place {
        Place(id: PlaceID(id), tripId: tripId, dayId: day, position: 0, name: id, category: .sight, kind: kind,
              estimatedCosts: costs, createdBy: me, createdAt: Date())
    }

    private func vnd(_ amount: Int64, _ type: CostType = .total) -> EstimatedCost {
        EstimatedCost(label: "x", amount: Money(amount, .vnd), type: type)
    }

    func testPlannedBudgetScopedToOneDayDropsOtherDaysAndUndated() {
        let d1 = TripDay(id: DayID("d1"), tripId: tripId, date: LocalDate(year: 2026, month: 12, day: 12), index: 1)
        let d2 = TripDay(id: DayID("d2"), tripId: tripId, date: LocalDate(year: 2026, month: 12, day: 13), index: 2)
        let places = [
            place("a", day: d1.id, costs: [vnd(100_000), vnd(20_000, .perPerson)]),
            place("b", day: d2.id, costs: [vnd(50_000)]),
            place("c", day: nil, kind: .budgetItem, costs: [vnd(7_000)]),
        ]
        let plan = BudgetCalculator.plan(days: [d1, d2], places: places, base: .vnd, rates: [], activeMembers: 3)

        let day = plan.scoped(to: d1.id)
        XCTAssertEqual(day.days.map(\.id), [d1.id])
        XCTAssertTrue(day.undated.isEmpty)
        XCTAssertEqual(day.totalBase, 160_000)  // 100k + 20k × 3
        XCTAssertEqual(day.lineCount, 2)

        let whole = plan.scoped(to: nil)
        XCTAssertEqual(whole.totalBase, 217_000)
        XCTAssertEqual(whole.lineCount, 4)
    }

    func testPlannedBudgetScopedHidesEmptyDays() {
        let d1 = TripDay(id: DayID("d1"), tripId: tripId, date: LocalDate(year: 2026, month: 12, day: 12), index: 1)
        let plan = BudgetCalculator.plan(days: [d1], places: [], base: .vnd, rates: [], activeMembers: 2)
        XCTAssertTrue(plan.scoped(to: nil).days.isEmpty)
    }

    func testCostSummaryPerPersonAndMissingRate() {
        let perPerson = place("p", day: nil, costs: [vnd(30_000, .perPerson), vnd(45_000, .perPerson)])
        let summary = BudgetCalculator.costSummary(perPerson, base: .vnd, rates: [], activeMembers: 4)
        XCTAssertEqual(summary.perPerson, Money(75_000, .vnd))
        XCTAssertEqual(summary.totalBase, 300_000)
        XCTAssertTrue(summary.missingFxCurrencies.isEmpty)

        let mixed = place("m", day: nil, costs: [vnd(10_000), EstimatedCost(label: "y", amount: Money(500, .usd), type: .total)])
        let noRate = BudgetCalculator.costSummary(mixed, base: .vnd, rates: [], activeMembers: 2)
        XCTAssertNil(noRate.perPerson)
        XCTAssertNil(noRate.totalBase)
        XCTAssertEqual(noRate.missingFxCurrencies, [.usd])
    }

    func testBudgetItemsEditableByOwnerOnlyWhileItineraryOpen() {
        XCTAssertTrue(ItineraryPermissions(trip: trip()).canEditItinerary)
        XCTAssertFalse(ItineraryPermissions(trip: trip(owner: false)).canEditItinerary)
        XCTAssertFalse(ItineraryPermissions(trip: trip(status: .settling)).canEditItinerary)
        XCTAssertFalse(ItineraryPermissions(trip: trip(archived: true)).canEditItinerary)
    }

    func testCategoryBreakdownFiltersCurrencyAndRoundsPercentDown() {
        let overview = SpendingOverview(
            period: .month, start: LocalDate(year: 2026, month: 12, day: 1), end: LocalDate(year: 2026, month: 12, day: 31),
            travel: .init(tripCount: 0, dayCount: 0, destinationCount: 0, favoriteCount: 0), totals: [], buckets: [],
            byCategory: [
                .init(currency: .vnd, category: .food, myShare: 200),
                .init(currency: .vnd, category: .transport, myShare: 100),
                .init(currency: .usd, category: .food, myShare: 999),
            ],
            trips: [], fetchedAt: Date()
        )
        let vnd = overview.categories(in: .vnd)
        XCTAssertEqual(vnd.shares.count, 2)
        XCTAssertEqual(vnd.total, 300)
        XCTAssertEqual(vnd.percent(of: vnd.shares[0]), 66)
        XCTAssertEqual(overview.categories(in: "EUR").percent(of: vnd.shares[0]), 0)
    }

    func testStatusTransitionsOwnerOnlyAndNeverArchived() {
        XCTAssertTrue(trip(status: .planning).canStart)
        XCTAssertTrue(trip(status: .planning).canEnd)
        XCTAssertFalse(trip(status: .ongoing).canStart)
        XCTAssertTrue(trip(status: .ongoing).canEnd)
        XCTAssertTrue(trip(status: .settled).canReopen)
        XCTAssertFalse(trip(status: .ongoing, owner: false).canEnd)
        XCTAssertFalse(trip(status: .settling, archived: true).canReopen)
        XCTAssertEqual(ChangeTripStatusUseCase.available(for: trip(status: .planning)), [.start, .end])
    }

    func testDailySpendingCoversTripDaysAndRoundsAverageHalfUp() {
        let stats = ExpenseStats(
            baseCurrency: .vnd, totalSpent: 5, expenseCount: 1, memberCount: 2, estimatedBudget: nil, byCategory: [],
            byDay: [.init(date: LocalDate(year: 2026, month: 12, day: 13), amountBase: 5)], byMember: []
        )
        let daily = DailySpending(
            stats: stats, tripStart: LocalDate(year: 2026, month: 12, day: 12), tripEnd: LocalDate(year: 2026, month: 12, day: 13)
        )
        XCTAssertEqual(daily.days.map(\.amountBase), [0, 5])
        XCTAssertEqual(daily.average, 3)  // 2.5 → 3
        XCTAssertEqual(stats.percent(of: 2), 40)
    }

    func testBudgetOverBy() {
        let plan = BudgetCalculator.plan(
            days: [], places: [place("c", day: nil, kind: .budgetItem, costs: [vnd(100)])], base: .vnd, rates: [], activeMembers: 1
        )
        XCTAssertNil(plan.overBy(spent: 100))
        XCTAssertEqual(plan.overBy(spent: 130), 30)
    }

    func testFrequentCurrenciesAndCategoryQuickRow() {
        XCTAssertEqual(frequentCurrencies(default: "THB", tripCurrencies: ["USD", "THB", "KRW"]), ["THB", "USD", "KRW", "VND", "EUR"])
        XCTAssertEqual(ExpenseCategory.quickRow(selected: .stay), [.stay, .food, .drinks, .transport])
        XCTAssertEqual(ExpenseCategory.quickRow(selected: .health).count, 4)
    }

    func testOverviewPreviewListsTimedByStartThenUntimedAndCountsTheRest() {
        func stop(_ id: String, start: Int?, position: Int) -> Place {
            Place(id: PlaceID(id), tripId: tripId, dayId: DayID("d1"), position: position, name: id, startMinute: start,
                  createdBy: me, createdAt: Date())
        }
        let timeline = TimelineLayout.layout(
            [stop("late", start: 600, position: 0), stop("free", start: nil, position: 1), stop("early", start: 480, position: 2),
             stop("noon", start: 720, position: 3)],
            nowMinute: nil
        )
        XCTAssertEqual(timeline.timed.map(\.place.name), ["early", "late", "noon"])
        let preview = timeline.overviewPreview()
        XCTAssertEqual(preview.shown.map(\.name), ["early", "late", "noon"])
        XCTAssertEqual(preview.more, 1)
    }
}
