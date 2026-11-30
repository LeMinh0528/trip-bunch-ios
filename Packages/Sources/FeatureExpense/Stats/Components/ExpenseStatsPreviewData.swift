import CoreModel
import ExpenseDomain
import SettlementDomain

enum ExpenseStatsPreviewData {
    typealias F = PreviewFixtures

    static var content: ExpenseStatsUiState {
        let stats = ExpenseStats(
            baseCurrency: .vnd, totalSpent: 6_400_000, expenseCount: 14, memberCount: 3, estimatedBudget: 4_200_000,
            byCategory: [
                .init(category: .food, amountBase: 2_600_000), .init(category: .stay, amountBase: 2_400_000),
                .init(category: .transport, amountBase: 1_400_000),
            ],
            byDay: [
                .init(date: LocalDate(year: 2026, month: 12, day: 12), amountBase: 3_400_000),
                .init(date: LocalDate(year: 2026, month: 12, day: 13), amountBase: 2_000_000),
                .init(date: LocalDate(year: 2026, month: 12, day: 14), amountBase: 1_000_000),
            ],
            byMember: [
                .init(memberId: F.minh, displayName: "Minh", amountBase: 3_600_000),
                .init(memberId: F.lan, displayName: "Lan Nguyễn Thị Phương Thảo", amountBase: 1_400_000),
            ]
        )
        let trip = F.trip()
        return ExpenseStatsUiState(
            trip: trip, chart: .loaded(stats),
            csv: CsvExport.make(
                trip: trip, members: F.members, expenses: F.expenses, balances: F.balances(trip), using: ExportTripCsvUseCase()
            )
        )
    }

    static var offline: ExpenseStatsUiState {
        var state = content
        state.chart = .offline
        state.isOnline = false
        return state
    }

    static var failedGenerating: ExpenseStatsUiState {
        var state = content
        state.chart = .failed
        state.pdf = .generating
        return state
    }

    #if DEBUG
    /// Design QA: a trip of `count` days from 01/12 with some 0đ days (SCR-013 Round 27 dense / scrolling chart).
    static func days(_ count: Int) -> ExpenseStatsUiState {
        var state = content
        let start = LocalDate(year: 2026, month: 12, day: 1)
        let pattern: [Int64] = [73, 39, 49, 24, 0, 100, 45, 29, 61, 16, 37, 53, 27, 65, 0, 19, 46, 31, 0, 12, 81]
        let byDay = (0..<count).compactMap { index -> ExpenseStats.DayTotal? in
            let value = pattern[index % pattern.count] * 24_500
            return value == 0 ? nil : .init(date: start.adding(days: index), amountBase: value)
        }
        let total = byDay.reduce(0) { $0 + $1.amountBase }
        guard case .loaded(let stats) = state.chart else { return state }
        state.chart = .loaded(ExpenseStats(
            baseCurrency: stats.baseCurrency, totalSpent: total, expenseCount: byDay.count, memberCount: 3,
            estimatedBudget: nil,
            byCategory: [
                .init(category: .food, amountBase: total / 2), .init(category: .stay, amountBase: total - total / 2),
            ],
            byDay: byDay,
            byMember: [
                .init(memberId: F.minh, displayName: "Minh", amountBase: total * 3 / 5),
                .init(memberId: F.lan, displayName: "Lan", amountBase: total - total * 3 / 5),
            ]
        ))
        state.trip?.startDate = start
        state.trip?.endDate = start.adding(days: count - 1)
        return state
    }
    #endif
}
