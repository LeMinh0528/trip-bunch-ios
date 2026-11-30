import CoreModel
import HistoryDomain
import SwiftUI
import TripDomain

/// Public entry of FeatureHistory (SCR-020).
public enum HistoryRoute: Hashable, Sendable {
    case history(TripID)
}

public struct HistoryDependencies: Sendable {
    let loadHistory: LoadHistoryUseCase
    let observeTripMembers: ObserveTripMembersUseCase
    let connectivity: any Connectivity

    public init(
        loadHistory: LoadHistoryUseCase, observeTripMembers: ObserveTripMembersUseCase, connectivity: any Connectivity
    ) {
        self.loadHistory = loadHistory
        self.observeTripMembers = observeTripMembers
        self.connectivity = connectivity
    }
}

/// Targets of a history row (FR-HIS-05); the App owns the stacks.
public struct HistoryNavigation {
    /// Expense rows → SCR-012. The id is the raw entity id of the entry.
    let openExpense: (TripID, String) -> Void
    /// Settlement rows → SCR-010 (plan section).
    let openSettlements: (TripID) -> Void
    /// Member rows → SCR-015 tab.
    let openMembers: (TripID) -> Void
    /// Itinerary / Wishlist rows → SCR-006.
    let openPlace: (TripID, String) -> Void

    public init(
        openExpense: @escaping (TripID, String) -> Void, openSettlements: @escaping (TripID) -> Void,
        openMembers: @escaping (TripID) -> Void, openPlace: @escaping (TripID, String) -> Void
    ) {
        self.openExpense = openExpense
        self.openSettlements = openSettlements
        self.openMembers = openMembers
        self.openPlace = openPlace
    }
}

@MainActor @ViewBuilder
public func historyView(_ route: HistoryRoute, dependencies: HistoryDependencies, navigation: HistoryNavigation) -> some View {
    switch route {
    case .history(let tripId):
        HistoryView(
            viewModel: HistoryViewModel(
                tripId: tripId, observeTripMembers: dependencies.observeTripMembers,
                loadHistory: dependencies.loadHistory, connectivity: dependencies.connectivity
            ),
            navigation: navigation
        )
    }
}
