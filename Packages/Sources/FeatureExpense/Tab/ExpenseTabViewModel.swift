import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import Foundation
import ItineraryDomain
import SettlementDomain
import TripDomain

@MainActor
final class ExpenseTabViewModel: ObservableObject {
    @Published private(set) var state = ExpenseTabUiState()
    let effects = EffectQueue<ExpenseTabUiEffect>()
    private let tripId: TripID
    private let deps: ExpenseDependencies

    init(tripId: TripID, dependencies: ExpenseDependencies) {
        self.tripId = tripId
        deps = dependencies
    }

    func observe() async {
        async let main: Void = observeMain()
        async let budget: Void = observeBudget()
        async let online: Void = observeOnline()
        _ = await (main, budget, online)
    }

    private func observeMain() async {
        let stream = combineLatest(
            deps.trips.observeTrip(tripId), deps.members.observeMembers(tripId),
            deps.expenses.observeExpenses(tripId), deps.observeBalances(tripId)
        )
        for await (trip, members, expenses, balances) in stream {
            state.trip = trip
            state.members = members
            state.expenses = expenses
            state.balances = balances
            state.isLoading = false
            if let trip, let balances, trip.status == .settling || trip.status == .settled {
                state.csv = CsvExport.make(trip: trip, members: members, expenses: expenses, balances: balances)
            } else {
                state.csv = nil
            }
        }
    }

    private func observeBudget() async {
        for await budget in deps.observePlannedBudget(tripId) {
            state.plannedBudget = budget.flatMap { $0.isEmpty ? nil : $0 }
        }
    }

    private func observeOnline() async {
        for await online in deps.connectivity.observeIsOnline() { state.isOnline = online }
    }

    func send(_ intent: ExpenseTabIntent) {
        switch intent {
        case .endTripTapped: state.showEndConfirm = true
        case .endTripDismissed: state.showEndConfirm = false
        case .endTripConfirmed: endTrip()
        case .addExpense: effects.send(.openForm(nil))
        case .openExpense(let expense):
            effects.send(expense.syncStatus == .rejected ? .openSyncStatus : .openDetail(expense.id))
        case .openMember(let member): effects.send(.openBalance(member))
        case .openMyBalance: if let me = state.me { effects.send(.openBalance(me)) }
        case .openStats: effects.send(.openStats)
        case .openSyncStatus: effects.send(.openSyncStatus)
        case .markPaid(let row): mark(row, paid: true)
        case .unmarkPaid(let row): mark(row, paid: false)
        case .showSheet(let sheet): state.sheet = sheet
        case .dismissSheet: state.sheet = nil
        case .setCategory(let category):
            state.filter.category = category
            state.sheet = nil
        case .setPayer(let payer):
            state.filter.payer = payer
            state.sheet = nil
        case .toggleInvolvesMe: state.filter.involvesMe.toggle()
        case .clearFilters: state.filter = ExpenseFilter()
        case .recordPlanned(let line):
            state.sheet = nil
            effects.send(.openForm(PlannedBudgetText.prefill(line)))
        case .openBudgetItem(let place):
            state.sheet = nil
            effects.send(.openBudgetItem(place))
        }
    }

    private func endTrip() {
        state.showEndConfirm = false
        guard let trip = state.trip, !state.isEnding else { return }
        state.isEnding = true
        Task {
            do {
                try await deps.changeStatus(trip, .end)
            } catch {
                effects.send(.snackbar(ErrorText.e3(tr("ext_err_end"), error: error)))
            }
            state.isEnding = false
        }
    }

    private func mark(_ row: PlanRow, paid: Bool) {
        guard let trip = state.trip, !state.busyRows.contains(row.id) else { return }
        guard state.isOnline else {
            effects.send(.snackbar(tr("ext_need_network")))
            return
        }
        state.busyRows.insert(row.id)
        let members = state.members
        Task {
            do {
                if paid {
                    try await deps.markPaid(row, trip: trip, members: members)
                } else {
                    try await deps.unmarkPaid(row, trip: trip, members: members)
                }
            } catch {
                let args = [
                    "amount": MoneyFormat.string(Money(row.settlement.amount, trip.baseCurrency)),
                    "to": ExpenseText.name(row.settlement.to, in: members),
                ]
                effects.send(.snackbar(ErrorText.e3(tr(paid ? "ext_err_mark_paid" : "ext_err_unmark", args), error: error)))
            }
            state.busyRows.remove(row.id)
        }
    }
}
