import AppComposition
import FeaturePrep
import FeatureTrips
import SwiftUI

/// FeatureTrips wired into the App: its dependencies from the container, its navigation closures, its route's view.
extension AppNavigator {
    func trips(_ route: TripsRoute, router: Router) -> AnyView {
        AnyView(tripsView(route, dependencies: tripsDependencies(router), navigation: tripsNavigation(router)))
    }

    private func tripsDependencies(_ router: Router) -> TripsDependencies {
        let c = container
        return TripsDependencies(
            trips: c.trips, members: c.members, auth: c.auth, connectivity: c.connectivity,
            observeSync: c.observeSyncState, observeList: c.observeTripList, createTrip: c.createTrip,
            updateTrip: c.updateTrip, previewDateChange: c.previewDateChange, toggleFavorite: c.toggleFavorite,
            changeStatus: c.changeTripStatus,
            setArchived: c.setTripArchived, setChat: c.setTripChat, deleteTrip: c.deleteTrip, leaveTrip: c.leaveTrip,
            transferOwner: c.transferOwner, setFxRate: c.setFxRate, observeBalances: c.observeBalances,
            getJoinLink: c.getJoinLink, chat: c.chat,
            tabs: TripTabsContent(
                itinerary: { tripId in view(.itinerary(.tab(tripId)), router: router) },
                prep: { tripId in
                    AnyView(prepView(tripId, dependencies: PrepDependencies(prep: c.prep, observeTripMembers: c.observeTripMembers)))
                },
                expenses: { tripId in view(.expense(.tab(tripId)), router: router) },
                members: { tripId in view(.members(.tab(tripId)), router: router) },
                chat: { tripId, exit in chat(tripId, exit: exit) }
            )
        )
    }

    private func tripsNavigation(_ router: Router) -> TripsNavigation {
        TripsNavigation(
            openTrip: { router.push(.trips(.detail($0))) },
            openCreateTrip: { router.present(.trips(.form(.create))) },
            openEditTrip: { router.present(.trips(.form(.edit($0)))) },
            openCalendar: { router.push(.trips(.calendar)) },
            openArchive: { router.push(.trips(.archive)) },
            openJoinScan: { router.present(.members(.scan)) },
            openJoinLink: { router.present(.members(.pasteLink)) },
            openUpgrade: { router.present(.auth(.signIn(.upgrade))) },
            openHistory: { router.push(.history(.history($0))) },
            openTripSettings: { router.push(.trips(.settings($0))) },
            openSyncStatus: { router.push(.sync(.status(focusTrip: $0))) },
            openMyBalance: { router.push(.expense(.balance($0, $1))) },
            tripCreated: { router.pushOnBase(.trips(.detail($0, showCreatedDialog: true))) },
            close: { router.close() },
            tripRemoved: { router.popBaseToRoot() }
        )
    }
}
