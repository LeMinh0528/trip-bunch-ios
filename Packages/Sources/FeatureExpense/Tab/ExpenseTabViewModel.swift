import CoreModel
import CoreModelUI
import ExpenseDomain
import Foundation
import ItineraryDomain
import Presentation
import SettlementDomain
import TripDomain

@MainActor
final class ExpenseTabViewModel: ObservableObject {
    @Published private(set) var state = ExpenseTabUiState()
    let effects = EffectQueue<ExpenseTabUiEffect>()
    private let tripId: TripID
    private let observeTripExpenses: ObserveTripExpensesUseCase
    private let observePlannedBudget: ObservePlannedBudgetUseCase
    private let connectivity: any Connectivity
    private let changeStatus: ChangeTripStatusUseCase
    private let markPaid: MarkSettlementPaidUseCase
    private let unmarkPaid: UnmarkSettlementPaidUseCase
    private let exportCsv: ExportTripCsvUseCase
    private let expenses: any ExpenseRepository

    init(
        tripId: TripID, observeTripExpenses: ObserveTripExpensesUseCase,
        observePlannedBudget: ObservePlannedBudgetUseCase, connectivity: any Connectivity,
        changeStatus: ChangeTripStatusUseCase, markPaid: MarkSettlementPaidUseCase,
        unmarkPaid: UnmarkSettlementPaidUseCase, exportCsv: ExportTripCsvUseCase, expenses: any ExpenseRepository
    ) {
        self.expenses = expenses
        self.tripId = tripId
        self.observeTripExpenses = observeTripExpenses
        self.observePlannedBudget = observePlannedBudget
        self.connectivity = connectivity
        self.changeStatus = changeStatus
        self.markPaid = markPaid
        self.unmarkPaid = unmarkPaid
        self.exportCsv = exportCsv
    }

    func observe() async {
        async let main: Void = observeMain()
        async let budget: Void = observeBudget()
        async let online: Void = observeOnline()
        async let conflicts: Void = observeTakenLatest()
        _ = await (main, budget, online, conflicts)
    }

    /// A queued write lost to someone else's newer edit (409): the list already shows the latest (FR-SYNC-04).
    private func observeTakenLatest() async {
        for await _ in expenses.observeTakenLatest(tripId) { effects.send(.info(tr("sync_taken_latest"))) }
    }

    private func observeMain() async {
        for await data in observeTripExpenses(tripId) {
            let (trip, members, expenses, balances) = (data.trip, data.members, data.expenses, data.balances)
            state.trip = trip
            state.members = members
            state.expenses = expenses
            state.balances = balances
            state.isLoading = false
            updatePlannedBudgetSheet()
            if let trip, let balances, trip.status == .settling || trip.status == .settled {
                state.csv = CsvExport.make(trip: trip, members: members, expenses: expenses, balances: balances, using: exportCsv)
            } else {
                state.csv = nil
            }
        }
    }

    private func observeBudget() async {
        for await budget in observePlannedBudget(tripId) {
            state.plannedBudget = budget.flatMap { $0.isEmpty ? nil : $0 }
            updatePlannedBudgetSheet()
        }
    }

    private func updatePlannedBudgetSheet() {
        guard let trip = state.trip, let budget = state.plannedBudget else {
            state.plannedBudgetSheet = nil
            return
        }
        state.plannedBudgetSheet = PlannedBudgetSheetState(budget: budget, dayId: nil, trip: trip)
    }

    private func observeOnline() async {
        for await online in connectivity.observeIsOnline() { state.isOnline = online }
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
                try await changeStatus(trip, .end)
            } catch let error as AppError where error.code == .invalidTransition {
                // Already ended elsewhere: name who did it when the server says so.
                let message = error.details["actor_display_name"].map {
                    tr("err_trip_changed_by", ["actor": $0, "change": tr("err_trip_change_ended")])
                } ?? tr("err_trip_changed_unknown")
                effects.send(.rule(title: tr("err_trip_changed_title"), message: message))
            } catch {
                effects.send(.endFailed(ErrorText.e3(tr("ext_err_end"), error: error)))
            }
            state.isEnding = false
        }
    }

    private func mark(_ row: PlanRow, paid: Bool) {
        guard let trip = state.trip, !state.busyRows.contains(row.id) else { return }
        guard state.isOnline else {
            effects.send(.info(tr("ext_need_network")))
            return
        }
        state.busyRows.insert(row.id)
        let members = state.members
        Task {
            do {
                if paid {
                    try await markPaid(row, trip: trip, members: members)
                } else {
                    try await unmarkPaid(row, trip: trip, members: members)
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
