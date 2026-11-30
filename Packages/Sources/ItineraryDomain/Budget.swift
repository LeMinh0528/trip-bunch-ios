import CoreModel
import Money
import TripDomain

/// Planned budget (FR-MAP-21/23): estimated costs of places that are in a day + budget items; Wishlist excluded.
/// `per_person` × active members (Owner, Participant, placeholder); converted to base with trip fx rates;
/// lines missing a rate are left out and reported.
public struct PlannedBudget: Sendable, Equatable {
    public struct Line: Sendable, Equatable, Identifiable {
        public let id: String
        public let placeId: PlaceID
        public let placeName: String
        public let kind: PlaceKind
        public let category: ExpenseCategory
        public let cost: EstimatedCost
        /// Total in the line currency (amount, or amount × members).
        public let lineTotal: Money
        /// nil when no fx rate for the currency.
        public let lineTotalBase: Int64?
        public let memberCount: Int
    }

    public struct Day: Sendable, Equatable, Identifiable {
        public let day: TripDay
        public let lines: [Line]
        public let totalBase: Int64
        public var id: DayID { day.id }
    }

    public let baseCurrency: CurrencyCode
    public let days: [Day]
    /// Budget items of a trip whose dates were removed: in `totalBase`, shown in the trip-level sheet only.
    public var undated: [Line] = []
    public let totalBase: Int64
    public let missingFxCurrencies: [CurrencyCode]

    public var lineCount: Int { days.reduce(0) { $0 + $1.lines.count } + undated.count }
    public var isEmpty: Bool { lineCount == 0 }

    public func total(for day: DayID) -> Int64 { days.first { $0.id == day }?.totalBase ?? 0 }

    /// How far `spent` (base) goes over the plan; nil when within it.
    public func overBy(spent: Int64) -> Int64? { spent > totalBase ? spent - totalBase : nil }

    /// What the "Khoản dự kiến" sheet lists: days that have lines (only `day` when given) and, trip-wide only, the
    /// undated budget items; `totalBase` / `lineCount` cover exactly those lines.
    public func scoped(to day: DayID?) -> PlannedBudget {
        let shownDays = days.filter { (day == nil || $0.id == day) && !$0.lines.isEmpty }
        let shownUndated = day == nil ? undated : []
        let total = shownDays.reduce(Int64(0)) { $0 + $1.totalBase }
            + shownUndated.reduce(Int64(0)) { $0 + ($1.lineTotalBase ?? 0) }
        let shownLines = shownDays.flatMap(\.lines) + shownUndated
        let missing = Set(shownLines.filter { $0.lineTotalBase == nil }.map(\.cost.amount.currency))
        return PlannedBudget(
            baseCurrency: baseCurrency, days: shownDays, undated: shownUndated, totalBase: total,
            missingFxCurrencies: missing.sorted()
        )
    }
}

/// Header and footer figures of a place's estimated costs (SCR-006 "Chi phí dự kiến").
public struct PlaceCostSummary: Sendable, Equatable {
    /// "Cả nhóm …" in base; nil when a line's currency has no trip rate.
    public let totalBase: Int64?
    public let baseCurrency: CurrencyCode
    /// "75.000đ / người": only when every line is per person in one currency.
    public let perPerson: Money?
    /// Line currencies without a trip rate (the warning tag).
    public let missingFxCurrencies: [CurrencyCode]
    public let memberCount: Int
}

public enum BudgetCalculator {
    public static func lineTotal(_ cost: EstimatedCost, activeMembers: Int) -> Money {
        cost.type == .total ? cost.amount : Money(cost.amount.amount * Int64(max(activeMembers, 0)), cost.amount.currency)
    }

    /// Base amount or nil when the currency has no trip rate.
    public static func toBase(_ money: Money, base: CurrencyCode, rates: [FxRate]) -> Int64? {
        if money.currency == base { return money.amount }
        guard let rate = rates.first(where: { $0.currency == money.currency })?.rateToBase else { return nil }
        return try? Conversion.toBase(amount: money.amount, currency: money.currency, base: base, rate: rate)
    }

    /// Sum of a place's own estimated costs in base (`estimatedTotalBase`, SCR-005/006); nil if a rate is missing.
    public static func placeTotalBase(_ place: Place, base: CurrencyCode, rates: [FxRate], activeMembers: Int) -> Int64? {
        var total: Int64 = 0
        for cost in place.estimatedCosts {
            guard let value = toBase(lineTotal(cost, activeMembers: activeMembers), base: base, rates: rates) else { return nil }
            total += value
        }
        return total
    }

    /// "Chi phí dự kiến" of one place (SCR-006).
    public static func costSummary(_ place: Place, base: CurrencyCode, rates: [FxRate], activeMembers: Int) -> PlaceCostSummary {
        let costs = place.estimatedCosts
        var perPerson: Money?
        if let currency = costs.first?.amount.currency,
           costs.allSatisfy({ $0.type == .perPerson && $0.amount.currency == currency }) {
            perPerson = Money(costs.reduce(0) { $0 + $1.amount.amount }, currency)
        }
        let rated = Set(rates.map(\.currency))
        let missing = Set(costs.map(\.amount.currency)).filter { $0 != base && !rated.contains($0) }
        return PlaceCostSummary(
            totalBase: placeTotalBase(place, base: base, rates: rates, activeMembers: activeMembers), baseCurrency: base,
            perPerson: perPerson, missingFxCurrencies: missing.sorted(), memberCount: activeMembers
        )
    }

    public static func plan(
        days: [TripDay], places: [Place], base: CurrencyCode, rates: [FxRate], activeMembers: Int
    ) -> PlannedBudget {
        var missing = Set<CurrencyCode>()
        var total: Int64 = 0
        func lines(of group: [Place]) -> (lines: [PlannedBudget.Line], total: Int64) {
            let sorted = group.sorted { ($0.startMinute ?? Int.max, $0.position) < ($1.startMinute ?? Int.max, $1.position) }
            var lines: [PlannedBudget.Line] = []
            var dayTotal: Int64 = 0
            for place in sorted {
                for (index, cost) in place.estimatedCosts.enumerated() {
                    let lineTotal = lineTotal(cost, activeMembers: activeMembers)
                    let lineBase = toBase(lineTotal, base: base, rates: rates)
                    if let lineBase { dayTotal += lineBase } else { missing.insert(cost.amount.currency) }
                    lines.append(PlannedBudget.Line(
                        id: "\(place.id.rawValue)#\(index)", placeId: place.id, placeName: place.name, kind: place.kind,
                        category: place.category, cost: cost, lineTotal: lineTotal, lineTotalBase: lineBase,
                        memberCount: activeMembers
                    ))
                }
            }
            total += dayTotal
            return (lines, dayTotal)
        }
        let planDays = days.sorted { $0.index < $1.index }.map { day -> PlannedBudget.Day in
            let group = lines(of: places.filter { $0.dayId == day.id })
            return PlannedBudget.Day(day: day, lines: group.lines, totalBase: group.total)
        }
        let undated = lines(of: places.filter { $0.dayId == nil && $0.kind == .budgetItem }).lines
        return PlannedBudget(baseCurrency: base, days: planDays, undated: undated, totalBase: total, missingFxCurrencies: missing.sorted())
    }
}
