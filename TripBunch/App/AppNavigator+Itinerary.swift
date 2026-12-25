import AppComposition
import CoreModel
import FeatureItinerary
import SwiftUI

/// FeatureItinerary wired into the App: its dependencies from the container, its navigation closures, its route's view.
extension AppNavigator {
    func itinerary(_ route: ItineraryRoute, router: Router) -> AnyView {
        AnyView(itineraryView(route, dependencies: itineraryDependencies, navigation: itineraryNavigation(router)))
    }

    private var itineraryDependencies: ItineraryDependencies {
        let c = container
        return ItineraryDependencies(
            observeItinerary: c.observeItinerary, savePlace: c.savePlace, deletePlace: c.deletePlace, movePlace: c.movePlace,
            scheduleWishlist: c.scheduleWishlistItems, toggleVote: c.togglePlaceVote, addDay: c.addTripDay,
            setLocation: c.setPlaceLocation, connectivity: c.connectivity
        )
    }

    private func itineraryNavigation(_ router: Router) -> ItineraryNavigation {
        ItineraryNavigation(
            open: { route in
                switch route {
                case .addItem, .editItem, .map: router.present(.itinerary(route))
                // ponytail: back to the trip's itinerary tab; the requested day is not preselected yet.
                case .tab(let tripId, _): showTrip(tripId, tab: .itinerary, from: router)
                case .place, .wishlist: router.push(.itinerary(route))
                }
            },
            openDayBudget: { router.present(.expense(.plannedBudget($0, dayId: $1))) },
            openTripEdit: { router.present(.trips(.form(.edit($0))), onDismiss: $1) },
            openSyncStatus: { router.push(.sync(.status(focusTrip: $0))) },
            close: { router.close() }
        )
    }
}
