import CoreModel
import ExpenseDomain
import SettlementDomain

enum ExpenseTabPreviewData {
    typealias F = PreviewFixtures

    static var ongoingOwner: ExpenseTabUiState {
        let trip = F.trip()
        return ExpenseTabUiState(
            isLoading: false, trip: trip, members: F.members, expenses: F.expenses, balances: F.balances(trip),
            plannedBudget: F.plannedBudget,
            plannedBudgetSheet: PlannedBudgetSheetState(budget: F.plannedBudget, dayId: nil, trip: trip)
        )
    }

    static var settlingParticipant: ExpenseTabUiState {
        let trip = F.trip(status: .settling, owner: false)
        let settlements = [
            Settlement(id: SettlementID("s1"), tripId: F.tripId, planRound: 1, from: F.minh, to: F.lan, amount: 300_000, status: .pending),
            Settlement(id: SettlementID("s2"), tripId: F.tripId, planRound: 1, from: F.phuc, to: F.lan, amount: 1_200_000, status: .paid),
        ]
        var state = ExpenseTabUiState(
            isLoading: false, trip: trip, members: F.members, expenses: F.expenses,
            balances: F.balances(trip, settlements: settlements)
        )
        if let balances = state.balances {
            state.csv = CsvExport.make(
                trip: trip, members: F.members, expenses: F.expenses, balances: balances, using: ExportTripCsvUseCase()
            )
        }
        return state
    }

    static var settled: ExpenseTabUiState {
        let trip = F.trip(status: .settled, owner: false)
        return ExpenseTabUiState(isLoading: false, trip: trip, members: F.members, expenses: F.expenses, balances: F.balances(trip))
    }

    static var empty: ExpenseTabUiState {
        let trip = F.trip(status: .planning)
        return ExpenseTabUiState(isLoading: false, trip: trip, members: F.members, balances: F.balances(trip, expenses: []))
    }

    static var offline: ExpenseTabUiState {
        var state = ongoingOwner
        state.isOnline = false
        return state
    }

    static var filteredEmpty: ExpenseTabUiState {
        var state = ongoingOwner
        state.filter = ExpenseFilter(category: .health)
        return state
    }
}
