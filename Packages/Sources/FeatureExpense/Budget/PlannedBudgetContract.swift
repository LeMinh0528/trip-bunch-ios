import CoreModel
import ExpenseDomain
import Foundation
import ItineraryDomain
import TripDomain

/// What the "Khoản dự kiến" sheet renders: route `.plannedBudget` and the SCR-010 planned budget card's sheet.
struct PlannedBudgetSheetState: Equatable {
    /// Only the lines the sheet lists, totals included (`PlannedBudget.scoped(to:)`).
    let budget: PlannedBudget
    let canRecord: Bool
    let canEditBudgetItems: Bool
    /// Today in the trip timezone while the trip is under way (that day opens first); nil → the first day opens.
    let today: LocalDate?

    /// `dayId`: one day only (opened from an itinerary day chip, SCR-005).
    init(budget: PlannedBudget, dayId: DayID?, trip: Trip, now: Date = Date()) {
        self.budget = budget.scoped(to: dayId)
        canRecord = ExpensePermissions.canAddExpense(trip: trip)
        canEditBudgetItems = ItineraryPermissions(trip: trip).canEditItinerary
        today = trip.phase(now: now) == .ongoing ? trip.today(now: now) : nil
    }
}

struct PlannedBudgetUiState: Equatable {
    /// nil while loading (or when the trip is gone).
    var sheet: PlannedBudgetSheetState?
}

enum PlannedBudgetIntent {
    case record(PlannedBudget.Line)
    case editBudgetItem(PlaceID)
    case close
}

enum PlannedBudgetUiEffect: Sendable {
    case openForm(ExpensePrefill)
    case openBudgetItem(PlaceID)
    case close
}
