import CoreModel
import ItineraryDomain
import SwiftUI
import TripDomain

/// Public entry of FeatureItinerary: route enum + view builder (CODING_RULES §2.3).
public enum ItineraryRoute: Hashable, Sendable {
    /// SCR-005 tab body, embedded under the SCR-028 band. `day` preselects a day (snackbar "Xem" of SCR-029).
    case tab(TripID, day: DayID? = nil)
    /// SCR-006.
    case place(TripID, PlaceID)
    /// SCR-007 create. `dayId == nil` ⇒ Wishlist; `startMinute` from an empty timeline slot.
    case addItem(TripID, dayId: DayID?, startMinute: Int? = nil)
    /// SCR-007 edit (budget item from "Khoản dự kiến", place edit from SCR-006, rejected draft from SCR-025).
    case editItem(TripID, PlaceID)
    /// SCR-029. `targetDay` + `targetStartMinute` when opened from an empty timeline slot (pick exactly one).
    case wishlist(TripID, targetDay: DayID? = nil, targetStartMinute: Int? = nil)
    /// SCR-038 trip map (iOS 17+), full screen. `day` opens on that day's filter.
    case map(TripID, day: DayID? = nil)
}

/// What the itinerary screens read and write; built by the App from `AppContainer` (use cases are built there).
public struct ItineraryDependencies {
    let observeItinerary: ObserveItineraryUseCase
    let savePlace: SavePlaceUseCase
    let deletePlace: DeletePlaceUseCase
    let movePlace: MovePlaceUseCase
    let scheduleWishlist: ScheduleWishlistItemsUseCase
    let toggleVote: TogglePlaceVoteUseCase
    let addDay: AddTripDayUseCase
    let setLocation: SetPlaceLocationUseCase
    let connectivity: any Connectivity

    public init(
        observeItinerary: ObserveItineraryUseCase, savePlace: SavePlaceUseCase, deletePlace: DeletePlaceUseCase,
        movePlace: MovePlaceUseCase, scheduleWishlist: ScheduleWishlistItemsUseCase, toggleVote: TogglePlaceVoteUseCase,
        addDay: AddTripDayUseCase, setLocation: SetPlaceLocationUseCase, connectivity: any Connectivity
    ) {
        self.observeItinerary = observeItinerary
        self.savePlace = savePlace
        self.deletePlace = deletePlace
        self.movePlace = movePlace
        self.scheduleWishlist = scheduleWishlist
        self.toggleVote = toggleVote
        self.addDay = addDay
        self.setLocation = setLocation
        self.connectivity = connectivity
    }
}

public struct ItineraryNavigation {
    /// Push / present another screen of this feature (place, add/edit form, wishlist, tab at a day).
    let open: @MainActor (ItineraryRoute) -> Void
    /// Day budget chip → "Khoản dự kiến" sheet of FeatureExpense filtered to the day.
    let openDayBudget: @MainActor (TripID, DayID) -> Void
    /// "Đặt ngày" / "Đặt ngày đi" → SCR-004 edit (FeatureTrips); the closure runs once that form is gone.
    let openTripEdit: @MainActor (TripID, (@MainActor () -> Void)?) -> Void
    /// Sync tag of a place → SCR-025 focused on the trip.
    let openSyncStatus: @MainActor (TripID) -> Void
    /// Back / dismiss the current screen (after save, delete, X).
    let close: @MainActor () -> Void

    public init(
        open: @escaping @MainActor (ItineraryRoute) -> Void,
        openDayBudget: @escaping @MainActor (TripID, DayID) -> Void,
        openTripEdit: @escaping @MainActor (TripID, (@MainActor () -> Void)?) -> Void,
        openSyncStatus: @escaping @MainActor (TripID) -> Void,
        close: @escaping @MainActor () -> Void
    ) {
        self.open = open
        self.openDayBudget = openDayBudget
        self.openTripEdit = openTripEdit
        self.openSyncStatus = openSyncStatus
        self.close = close
    }
}

@MainActor @ViewBuilder
public func itineraryView(
    _ route: ItineraryRoute, dependencies d: ItineraryDependencies, navigation: ItineraryNavigation
) -> some View {
    switch route {
    case .tab(let tripId, let day):
        ItineraryView(
            viewModel: ItineraryViewModel(
                tripId: tripId, initialDay: day, observeItinerary: d.observeItinerary, connectivity: d.connectivity,
                addDay: d.addDay, movePlace: d.movePlace
            ),
            navigation: navigation
        )
    case .place(let tripId, let placeId):
        PlaceDetailView(
            viewModel: PlaceDetailViewModel(
                tripId: tripId, placeId: placeId, observeItinerary: d.observeItinerary, deletePlace: d.deletePlace,
                movePlace: d.movePlace, scheduleWishlist: d.scheduleWishlist, toggleVote: d.toggleVote
            ),
            navigation: navigation
        )
    case .addItem(let tripId, let dayId, let startMinute):
        PlaceFormView(
            viewModel: PlaceFormViewModel(
                tripId: tripId, mode: .create(dayId: dayId, startMinute: startMinute),
                observeItinerary: d.observeItinerary, savePlace: d.savePlace, deletePlace: d.deletePlace
            ),
            navigation: navigation
        )
    case .editItem(let tripId, let placeId):
        PlaceFormView(
            viewModel: PlaceFormViewModel(
                tripId: tripId, mode: .edit(placeId), observeItinerary: d.observeItinerary, savePlace: d.savePlace,
                deletePlace: d.deletePlace
            ),
            navigation: navigation
        )
    case .wishlist(let tripId, let targetDay, let targetStartMinute):
        WishlistView(
            viewModel: WishlistViewModel(
                tripId: tripId, target: targetDay.map { WishlistTarget(dayId: $0, startMinute: targetStartMinute) },
                observeItinerary: d.observeItinerary, movePlace: d.movePlace, scheduleWishlist: d.scheduleWishlist,
                toggleVote: d.toggleVote
            ),
            navigation: navigation
        )
    case .map(let tripId, let day):
        if #available(iOS 17, *) {
            TripMapView(
                viewModel: TripMapViewModel(
                    tripId: tripId, initialDay: day, observeItinerary: d.observeItinerary, setLocation: d.setLocation
                ),
                navigation: navigation
            )
        }
    }
}
