import AppComposition
import CoreModel
import FeatureSync
import SwiftUI
import Sync

/// FeatureSync wired into the App: its dependencies from the container, its navigation closures, its route's view.
extension AppNavigator {
    func sync(_ route: SyncRoute, router: Router) -> AnyView {
        AnyView(syncView(route, dependencies: syncDependencies, navigation: syncNavigation(router)))
    }

    private var syncDependencies: SyncDependencies {
        SyncDependencies(
            observeState: container.observeSyncState, discard: container.discardSyncItem, retry: container.retrySyncItem,
            trips: container.trips,
            connectivity: container.connectivity
        )
    }

    private func syncNavigation(_ router: Router) -> SyncNavigation {
        let retry = container.retrySyncItem
        return SyncNavigation(editItem: { item in
            let tripId = item.tripId
            // ponytail: the edited draft is re-queued when the form closes; the real engine replaces the rejected row.
            let requeue: @MainActor () -> Void = { Task { try? await retry(item.id) } }
            switch item.entity {
            case .expense: router.present(.expense(.form(tripId, expenseId: ExpenseID(item.entityId), prefill: nil)), onDismiss: requeue)
            case .place: router.present(.itinerary(.editItem(tripId, PlaceID(item.entityId))), onDismiss: requeue)
            case .placeVote, .tripFavorite, .chatMessage, .prepItem: break
            }
        })
    }
}
