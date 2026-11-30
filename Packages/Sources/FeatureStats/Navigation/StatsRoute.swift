import CoreModel
import ExpenseDomain
import SwiftUI

/// Public entry of FeatureStats (SCR-026, root tab "Thống kê").
public enum StatsRoute: Hashable, Sendable {
    case overview
}

public struct StatsDependencies: Sendable {
    let getMySpending: GetMySpendingUseCase
    let connectivity: any Connectivity

    public init(getMySpending: GetMySpendingUseCase, connectivity: any Connectivity) {
        self.getMySpending = getMySpending
        self.connectivity = connectivity
    }
}

public struct StatsNavigation {
    /// Trip row → SCR-013 of that trip.
    let openTripStats: (TripID) -> Void

    public init(openTripStats: @escaping (TripID) -> Void) { self.openTripStats = openTripStats }
}

@MainActor @ViewBuilder
public func statsView(_ route: StatsRoute, dependencies: StatsDependencies, navigation: StatsNavigation) -> some View {
    switch route {
    case .overview:
        SpendingOverviewView(viewModel: SpendingOverviewViewModel(getMySpending: dependencies.getMySpending, connectivity: dependencies.connectivity), navigation: navigation)
    }
}
