import CoreModel
import SwiftUI
import Sync
import TripDomain

/// Public entry of FeatureSync.
public enum SyncRoute: Hashable, Sendable {
    /// SCR-025, app-wide and grouped by trip. `focusTrip` scrolls to that trip's block (badge of SCR-028).
    case status(focusTrip: TripID?)
}

public struct SyncDependencies {
    let observeState: ObserveSyncStateUseCase
    let discard: DiscardSyncItemUseCase
    let retry: RetrySyncItemUseCase
    let trips: any TripRepository
    let connectivity: any Connectivity

    public init(
        observeState: ObserveSyncStateUseCase, discard: DiscardSyncItemUseCase, retry: RetrySyncItemUseCase,
        trips: any TripRepository, connectivity: any Connectivity
    ) {
        self.observeState = observeState
        self.discard = discard
        self.retry = retry
        self.trips = trips
        self.connectivity = connectivity
    }
}

public struct SyncNavigation {
    /// "Sửa" on a rejected item: open the entity form with the local draft (SCR-011 expense, SCR-006 place).
    /// After a successful save the App should call `RetrySyncItemUseCase` with `item.id`.
    public var editItem: (SyncItem) -> Void

    public init(editItem: @escaping (SyncItem) -> Void) { self.editItem = editItem }
}

@MainActor @ViewBuilder
public func syncView(_ route: SyncRoute, dependencies: SyncDependencies, navigation: SyncNavigation) -> some View {
    switch route {
    case .status(let focusTrip):
        SyncStatusView(viewModel: SyncStatusViewModel(
                focusTrip: focusTrip, observeState: dependencies.observeState, discard: dependencies.discard,
                retry: dependencies.retry, trips: dependencies.trips, connectivity: dependencies.connectivity
            ), navigation: navigation)
    }
}
