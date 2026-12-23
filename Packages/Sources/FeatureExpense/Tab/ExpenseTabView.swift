import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SettlementDomain
import SwiftUI
import TripDomain

/// SCR-010 entry: owns the ViewModel, maps effects to navigation and snackbars.
struct ExpenseTabView: View {
    @StateObject private var viewModel: ExpenseTabViewModel
    private let navigation: ExpenseNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> ExpenseTabViewModel, navigation: ExpenseNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        ExpenseTabScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() { handle(effect) }
            }
    }

    private func handle(_ effect: ExpenseTabUiEffect) {
        guard let tripId = viewModel.state.trip?.id else { return }
        switch effect {
        case .info(let text): snackbar = SnackbarMessage(text)
        case .snackbar(let text): snackbar = SnackbarMessage(text, style: .error)
        case .endFailed(let text):
            snackbar = SnackbarMessage(text, kind: .error, actionTitle: tr("action_retry")) { viewModel.send(.endTripConfirmed) }
        case .rule(let title, let message): snackbar = SnackbarMessage(message, kind: .rule, title: title, icon: Icon.sync)
        case .openForm(let prefill): navigation.openForm(tripId, nil, prefill)
        case .openDetail(let id): navigation.openDetail(tripId, id)
        case .openBalance(let member): navigation.openBalance(tripId, member)
        case .openStats: navigation.openStats(tripId)
        case .openSyncStatus: navigation.openSyncStatus(tripId)
        case .openBudgetItem(let place): navigation.openBudgetItem(tripId, place)
        }
    }
}

/// Stateless SCR-010 body, in FR-EXP-24 order.
struct ExpenseTabScreen: View {
    let state: ExpenseTabUiState
    let onIntent: (ExpenseTabIntent) -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if state.isLoading {
                LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
            } else if let trip = state.trip {
                content(trip)
                if state.canAddExpense && !state.isEmpty {
                    ExtendedFab(tr("ext_add_fab")) { onIntent(.addExpense) }
                        .padding(.trailing, Spacing.lg)
                        .padding(.bottom, Spacing.lg)
                }
            }
        }
        .tripDialog(isPresented: Binding(get: { state.showEndConfirm }, set: { _ in })) {
            TripDialog(
                kind: .brand, icon: Icon.flag, title: tr("ext_end_confirm_title"), message: endConfirmMessage,
                primary: .init(tr("ext_end_confirm")) { onIntent(.endTripConfirmed) },
                cancel: .init(tr("action_cancel")) { onIntent(.endTripDismissed) }
            )
        }
        .sheet(isPresented: sheetBinding(.plannedBudget)) {
            if let sheet = state.plannedBudgetSheet {
                PlannedBudgetSheetContent(
                    state: sheet,
                    onRecord: { onIntent(.recordPlanned($0)) }, onEditBudgetItem: { onIntent(.openBudgetItem($0)) },
                    onClose: { onIntent(.dismissSheet) }
                )
                .fullHeightSheet()
            }
        }
        .sheet(isPresented: sheetBinding(.categoryFilter)) {
            CategoryPickerSheet(
                selected: state.filter.category, allTitle: tr("flt_category_all"),
                onSelect: { onIntent(.setCategory($0)) }, onClose: { onIntent(.dismissSheet) }
            )
            .fullHeightSheet()
        }
        .sheet(isPresented: sheetBinding(.payerFilter)) {
            PayerFilterSheet(
                members: state.members, selected: state.filter.payer,
                onSelect: { onIntent(.setPayer($0)) }
            )
            .shortSheet()
        }
    }

    private func content(_ trip: Trip) -> some View {
        // No expenses: no FAB (the empty state has the button); the empty state centres under the cards.
        ScreenBody(clearsFab: !state.isEmpty, fillsViewport: state.isEmpty) {
            TripStatusCards(state: state, onIntent: onIntent)
            SummaryCard(trip: trip, balances: state.balances, hasExpenses: !state.isEmpty)
            if let budget = state.plannedBudget {
                PlannedBudgetCard(budget: budget, spent: state.balances?.totalSpent ?? 0) {
                    onIntent(.showSheet(.plannedBudget))
                }
            }
            if state.isEmpty {
                EmptyState(
                    illustration: Illustration(.emptyExpenses),
                    title: tr("ext_empty")
                ) {
                    if state.canAddExpense { PrimaryButton(tr("ext_empty_add"), icon: Icon.add) { onIntent(.addExpense) } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                if let balances = state.balances, let me = state.me {
                    MyBalanceCard(balance: balances.balance(of: me)?.balance ?? 0, currency: trip.baseCurrency) {
                        onIntent(.openMyBalance)
                    }
                    MemberBalanceSection(balances: balances, members: state.members) { onIntent(.openMember($0)) }
                    PlanSection(state: state, balances: balances, onIntent: onIntent)
                }
                ExpenseListSection(state: state, onIntent: onIntent)
                GroupedSection {
                    Button { onIntent(.openStats) } label: {
                        ListRow(title: tr("ext_open_stats"), leadingIcon: Icon.chart, leadingTile: true, showsChevron: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var endConfirmMessage: String {
        guard state.unsyncedCount > 0 else { return tr("ext_end_confirm_body") }
        return tr("ext_end_confirm_body") + "\n\n" + tr("ext_end_confirm_unsynced", ["n": String(state.unsyncedCount)])
    }

    private func sheetBinding(_ sheet: ExpenseTabUiState.Sheet) -> Binding<Bool> {
        Binding(get: { state.sheet == sheet }, set: { if !$0 { onIntent(.dismissSheet) } })
    }
}

#Preview("Ongoing · Owner") {
    ExpenseTabScreen(state: ExpenseTabPreviewData.ongoingOwner, onIntent: { _ in })
}

#Preview("Settling · Participant") {
    ExpenseTabScreen(state: ExpenseTabPreviewData.settlingParticipant, onIntent: { _ in })
}

#Preview("Settled · read-only") {
    ExpenseTabScreen(state: ExpenseTabPreviewData.settled, onIntent: { _ in })
}

#Preview("Empty") {
    ExpenseTabScreen(state: ExpenseTabPreviewData.empty, onIntent: { _ in })
}

#Preview("Offline") {
    ExpenseTabScreen(state: ExpenseTabPreviewData.offline, onIntent: { _ in })
}

#Preview("Filtered · no match") {
    ExpenseTabScreen(state: ExpenseTabPreviewData.filteredEmpty, onIntent: { _ in })
}

#Preview("Loading") {
    ExpenseTabScreen(state: ExpenseTabUiState(), onIntent: { _ in })
}
