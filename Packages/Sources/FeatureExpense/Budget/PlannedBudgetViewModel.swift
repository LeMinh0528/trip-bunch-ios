import CoreModel
import Foundation
import ItineraryDomain
import Presentation
import TripDomain

@MainActor
final class PlannedBudgetViewModel: ObservableObject {
    @Published private(set) var state = PlannedBudgetUiState()
    let effects = EffectQueue<PlannedBudgetUiEffect>()
    private let tripId: TripID
    private let dayId: DayID?
    private let trips: any TripRepository
    private let observePlannedBudget: ObservePlannedBudgetUseCase

    init(tripId: TripID, dayId: DayID?, trips: any TripRepository, observePlannedBudget: ObservePlannedBudgetUseCase) {
        self.tripId = tripId
        self.dayId = dayId
        self.trips = trips
        self.observePlannedBudget = observePlannedBudget
    }

    func observe() async {
        for await (trip, budget) in combineLatest(trips.observeTrip(tripId), observePlannedBudget(tripId)) {
            guard let trip, let budget else {
                state.sheet = nil
                continue
            }
            state.sheet = PlannedBudgetSheetState(budget: budget, dayId: dayId, trip: trip)
        }
    }

    func send(_ intent: PlannedBudgetIntent) {
        switch intent {
        case .record(let line): effects.send(.openForm(PlannedBudgetText.prefill(line)))
        case .editBudgetItem(let place): effects.send(.openBudgetItem(place))
        case .close: effects.send(.close)
        }
    }
}
