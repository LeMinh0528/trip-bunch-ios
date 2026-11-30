import CoreModel
import Foundation

/// SCR-013 (server `/expense-stats`; only `kind = expense`).
public struct ExpenseStats: Sendable, Equatable {
    public struct CategoryTotal: Sendable, Equatable, Identifiable {
        public let category: ExpenseCategory
        public let amountBase: Int64
        public var id: ExpenseCategory { category }
        public init(category: ExpenseCategory, amountBase: Int64) {
            self.category = category
            self.amountBase = amountBase
        }
    }

    public struct DayTotal: Sendable, Equatable, Identifiable {
        public let date: LocalDate
        public let amountBase: Int64
        public var id: LocalDate { date }
        public init(date: LocalDate, amountBase: Int64) {
            self.date = date
            self.amountBase = amountBase
        }
    }

    public struct MemberTotal: Sendable, Equatable, Identifiable {
        public let memberId: MemberID
        public let displayName: String
        public let amountBase: Int64
        public var id: MemberID { memberId }
        public init(memberId: MemberID, displayName: String, amountBase: Int64) {
            self.memberId = memberId
            self.displayName = displayName
            self.amountBase = amountBase
        }
    }

    public let baseCurrency: CurrencyCode
    public let totalSpent: Int64
    public let expenseCount: Int
    public let memberCount: Int
    public let estimatedBudget: Int64?
    public let byCategory: [CategoryTotal]
    public let byDay: [DayTotal]
    public let byMember: [MemberTotal]

    public init(
        baseCurrency: CurrencyCode, totalSpent: Int64, expenseCount: Int, memberCount: Int, estimatedBudget: Int64?,
        byCategory: [CategoryTotal], byDay: [DayTotal], byMember: [MemberTotal]
    ) {
        self.baseCurrency = baseCurrency
        self.totalSpent = totalSpent
        self.expenseCount = expenseCount
        self.memberCount = memberCount
        self.estimatedBudget = estimatedBudget
        self.byCategory = byCategory
        self.byDay = byDay
        self.byMember = byMember
    }

    /// Whole percent of `totalSpent`, rounded down; 0 when nothing was spent.
    public func percent(of amount: Int64) -> Int64 { totalSpent > 0 ? amount * 100 / totalSpent : 0 }
}

/// "Theo ngày" (SCR-013): every day from the first to the last of trip dates ∪ expense days (0 where nothing was
/// spent), and the daily average: total / days, rounded half up to the minor unit.
public struct DailySpending: Sendable, Equatable {
    public let days: [ExpenseStats.DayTotal]
    public let average: Int64

    public init(stats: ExpenseStats, tripStart: LocalDate?, tripEnd: LocalDate?) {
        let spent = Dictionary(stats.byDay.map { ($0.date, $0.amountBase) }, uniquingKeysWith: +)
        let dates = stats.byDay.map(\.date) + [tripStart, tripEnd].compactMap { $0 }
        if let first = dates.min(), let last = dates.max() {
            days = (0...first.days(until: last)).map { offset in
                let date = first.adding(days: offset)
                return ExpenseStats.DayTotal(date: date, amountBase: spent[date] ?? 0)
            }
        } else {
            days = []
        }
        let count = Int64(days.count)
        average = count > 0 ? (stats.totalSpent * 2 + count) / (count * 2) : 0
    }
}

/// PDF report job (SCR-013): poll until ready, link valid 24h.
public struct ReportJob: Sendable, Equatable {
    public enum Status: Sendable, Equatable { case generating, ready(URL), failed }
    public let status: Status
    public init(status: Status) { self.status = status }
}

/// SCR-026 periods.
public enum StatsPeriod: String, Sendable, CaseIterable {
    case week, month, year
}

/// `GET /me/stats` for one period (SCR-026). Amounts never mixed across currencies (FR-EXP-26).
public struct SpendingOverview: Sendable, Equatable {
    public struct CurrencyTotals: Sendable, Equatable, Identifiable {
        public let currency: CurrencyCode
        public let tripCount: Int
        public let myPaid: Int64
        public let myShare: Int64
        public let tripTotal: Int64
        public var id: CurrencyCode { currency }
        public init(currency: CurrencyCode, tripCount: Int, myPaid: Int64, myShare: Int64, tripTotal: Int64) {
            self.currency = currency
            self.tripCount = tripCount
            self.myPaid = myPaid
            self.myShare = myShare
            self.tripTotal = tripTotal
        }
    }

    public struct Bucket: Sendable, Equatable, Identifiable {
        public let start: LocalDate
        public let currency: CurrencyCode
        public let myPaid: Int64
        public var id: String { "\(currency.rawValue)-\(start)" }
        public init(start: LocalDate, currency: CurrencyCode, myPaid: Int64) {
            self.start = start
            self.currency = currency
            self.myPaid = myPaid
        }
    }

    public struct CategoryShare: Sendable, Equatable, Identifiable {
        public let currency: CurrencyCode
        public let category: ExpenseCategory
        public let myShare: Int64
        public var id: String { "\(currency.rawValue)-\(category.rawValue)" }
        public init(currency: CurrencyCode, category: ExpenseCategory, myShare: Int64) {
            self.currency = currency
            self.category = category
            self.myShare = myShare
        }
    }

    public struct TripRow: Sendable, Equatable, Identifiable {
        public let tripId: TripID
        public let title: String
        public let icon: TripIconKey
        public let color: TripColorKey
        public let isFavorite: Bool
        public let startDate: LocalDate?
        public let endDate: LocalDate?
        public let destinationName: String?
        public let daysInPeriod: Int
        public let baseCurrency: CurrencyCode
        public let myPaid: Int64
        public let myShare: Int64
        public var id: TripID { tripId }
        public init(
            tripId: TripID, title: String, icon: TripIconKey, color: TripColorKey, isFavorite: Bool, startDate: LocalDate?,
            endDate: LocalDate?, destinationName: String?, daysInPeriod: Int, baseCurrency: CurrencyCode, myPaid: Int64, myShare: Int64
        ) {
            self.tripId = tripId
            self.title = title
            self.icon = icon
            self.color = color
            self.isFavorite = isFavorite
            self.startDate = startDate
            self.endDate = endDate
            self.destinationName = destinationName
            self.daysInPeriod = daysInPeriod
            self.baseCurrency = baseCurrency
            self.myPaid = myPaid
            self.myShare = myShare
        }
    }

    public struct Travel: Sendable, Equatable {
        public let tripCount: Int
        public let dayCount: Int
        public let destinationCount: Int
        public let favoriteCount: Int
        public init(tripCount: Int, dayCount: Int, destinationCount: Int, favoriteCount: Int) {
            self.tripCount = tripCount
            self.dayCount = dayCount
            self.destinationCount = destinationCount
            self.favoriteCount = favoriteCount
        }
    }

    public let period: StatsPeriod
    /// Inclusive range of the period.
    public let start: LocalDate
    public let end: LocalDate
    public let travel: Travel
    public let totals: [CurrencyTotals]
    public let buckets: [Bucket]
    public let byCategory: [CategoryShare]
    public let trips: [TripRow]
    public let fetchedAt: Date

    public init(
        period: StatsPeriod, start: LocalDate, end: LocalDate, travel: Travel, totals: [CurrencyTotals],
        buckets: [Bucket], byCategory: [CategoryShare], trips: [TripRow], fetchedAt: Date
    ) {
        self.period = period
        self.start = start
        self.end = end
        self.travel = travel
        self.totals = totals
        self.buckets = buckets
        self.byCategory = byCategory
        self.trips = trips
        self.fetchedAt = fetchedAt
    }

    public var isEmpty: Bool { trips.isEmpty }

    /// "Theo danh mục" of one currency: my shares with their total (the meters' denominator).
    public func categories(in currency: CurrencyCode) -> CategoryBreakdown {
        let shares = byCategory.filter { $0.currency == currency }
        return CategoryBreakdown(shares: shares, total: shares.reduce(Int64(0)) { $0 + $1.myShare })
    }

    public struct CategoryBreakdown: Sendable, Equatable {
        public let shares: [CategoryShare]
        public let total: Int64

        /// Whole percent of `total`, rounded down; 0 when there is nothing.
        public func percent(of share: CategoryShare) -> Int64 { total > 0 ? share.myShare * 100 / total : 0 }
    }
}
