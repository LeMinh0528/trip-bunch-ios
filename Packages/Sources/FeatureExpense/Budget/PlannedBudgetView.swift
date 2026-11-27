import CoreModel
import DesignSystem
import ExpenseDomain
import ItineraryDomain
import SwiftUI
import TripDomain

/// Route `.plannedBudget`: the sheet opened from an itinerary day chip (SCR-005).
struct PlannedBudgetView: View {
    @StateObject private var viewModel: PlannedBudgetViewModel
    private let navigation: ExpenseNavigation

    init(viewModel: @autoclosure @escaping () -> PlannedBudgetViewModel, navigation: ExpenseNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        Group {
            if let budget = viewModel.state.budget, let trip = viewModel.state.trip {
                PlannedBudgetSheetContent(
                    budget: budget, dayId: viewModel.dayId, canRecord: ExpensePermissions.canAdd(trip: trip),
                    canEditBudgetItems: trip.isOwner && !trip.lockState.itineraryLocked,
                    onRecord: { navigation.openForm(trip.id, nil, PlannedBudgetText.prefill($0)) },
                    onEditBudgetItem: { navigation.openBudgetItem(trip.id, $0) },
                    onClose: { navigation.close() },
                    today: trip.phase() == .ongoing ? trip.today() : nil
                )
            } else {
                LoadingState()
            }
        }
        .task { await viewModel.observe() }
    }
}

struct PlannedBudgetUiState: Equatable {
    var trip: Trip?
    var budget: PlannedBudget?
}

@MainActor
final class PlannedBudgetViewModel: ObservableObject {
    @Published private(set) var state = PlannedBudgetUiState()
    let dayId: DayID?
    private let tripId: TripID
    private let deps: ExpenseDependencies

    init(tripId: TripID, dayId: DayID?, dependencies: ExpenseDependencies) {
        self.tripId = tripId
        self.dayId = dayId
        deps = dependencies
    }

    func observe() async {
        for await (trip, budget) in combineLatest(deps.trips.observeTrip(tripId), deps.observePlannedBudget(tripId)) {
            state = PlannedBudgetUiState(trip: trip, budget: budget)
        }
    }
}
