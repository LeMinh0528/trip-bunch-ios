import AppComposition
import CoreModel
import FeatureChat
import FeatureTrips
import SwiftUI

/// FeatureChat wired into the App: the room is presented by the trip detail (SCR-028), which handles every exit.
extension AppNavigator {
    func chat(_ tripId: TripID, exit: @escaping @MainActor (TripChatExit) -> Void) -> AnyView {
        let c = container
        let banners = app.banners
        return AnyView(chatView(
            tripId,
            dependencies: ChatDependencies(
                chat: c.chat, observeTripMembers: c.observeTripMembers, connectivity: c.connectivity,
                sendMessage: c.sendChatMessage
            ),
            navigation: ChatNavigation(
                close: { exit(.close) }, openMembers: { exit(.members) }, openSyncStatus: { exit(.syncStatus) },
                closedRemotely: { exit(.closedRemotely) }
            )
        )
        // Its messages make no banner while the room is on screen.
        .onAppear { banners.visibleChatTripId = tripId }
        .onDisappear { if banners.visibleChatTripId == tripId { banners.visibleChatTripId = nil } })
    }
}
