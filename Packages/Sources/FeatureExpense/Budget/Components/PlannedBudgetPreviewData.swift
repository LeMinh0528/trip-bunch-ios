import CoreModel

enum PlannedBudgetPreviewData {
    typealias F = PreviewFixtures

    static var trip: PlannedBudgetUiState {
        PlannedBudgetUiState(sheet: PlannedBudgetSheetState(budget: F.plannedBudget, dayId: nil, trip: F.trip()))
    }

    static var dayReadOnly: PlannedBudgetUiState {
        PlannedBudgetUiState(sheet: PlannedBudgetSheetState(
            budget: F.plannedBudget, dayId: DayID("d2"), trip: F.trip(status: .settled, owner: false)
        ))
    }
}
