import CoreModel
import ExpenseDomain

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
            csv: CsvExport.make(trip: trip, members: F.members, expenses: F.expenses, balances: F.balances(trip))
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
}
