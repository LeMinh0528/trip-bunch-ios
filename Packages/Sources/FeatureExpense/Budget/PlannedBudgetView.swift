import CoreModel
import DesignSystem
import SwiftUI

/// Route `.plannedBudget`: the sheet opened from an itinerary day chip (SCR-005).
struct PlannedBudgetView: View {
    @StateObject private var viewModel: PlannedBudgetViewModel
    private let tripId: TripID
    private let navigation: ExpenseNavigation

    init(
        viewModel: @autoclosure @escaping () -> PlannedBudgetViewModel, tripId: TripID, navigation: ExpenseNavigation
    ) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.tripId = tripId
        self.navigation = navigation
    }

    var body: some View {
        PlannedBudgetScreen(state: viewModel.state, onIntent: viewModel.send)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openForm(let prefill): navigation.openForm(tripId, nil, prefill)
                    case .openBudgetItem(let place): navigation.openBudgetItem(tripId, place)
                    case .close: navigation.close()
                    }
                }
            }
    }
}

struct PlannedBudgetScreen: View {
    let state: PlannedBudgetUiState
    let onIntent: (PlannedBudgetIntent) -> Void

    var body: some View {
        if let sheet = state.sheet {
            PlannedBudgetSheetContent(
                state: sheet,
                onRecord: { onIntent(.record($0)) },
                onEditBudgetItem: { onIntent(.editBudgetItem($0)) },
                onClose: { onIntent(.close) }
            )
        } else {
            LoadingState()
        }
    }
}

#Preview("Trip") { PlannedBudgetScreen(state: PlannedBudgetPreviewData.trip, onIntent: { _ in }) }
#Preview("One day · read-only") { PlannedBudgetScreen(state: PlannedBudgetPreviewData.dayReadOnly, onIntent: { _ in }) }
#Preview("Loading") { PlannedBudgetScreen(state: PlannedBudgetUiState(), onIntent: { _ in }) }
