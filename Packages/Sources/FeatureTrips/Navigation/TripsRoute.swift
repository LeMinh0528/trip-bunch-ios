import CoreModel
import Sync
import SwiftUI
import TripDomain
import UserDomain

/// Public entry of FeatureTrips: route enum, dependencies, navigation callbacks and the view builder.
public enum TripsRoute: Hashable, Sendable {
    /// SCR-003 Home tab root.
    case list
    /// SCR-027.
    case calendar
    /// SCR-004 (present modally).
    case form(TripFormMode)
    /// SCR-028 shell; `showCreatedDialog` right after creating the trip.
    case detail(TripID, tab: TripTab = .itinerary, showCreatedDialog: Bool = false)
    /// SCR-022.
    case settings(TripID)
}

public enum TripFormMode: Hashable, Sendable {
    case create
    case edit(TripID)
}

public enum TripTab: Hashable, Sendable, CaseIterable {
    case itinerary, expenses, members
}

/// Bodies of the three trip tabs, provided by FeatureItinerary / FeatureExpense / FeatureMembers via the App.
public struct TripTabsContent {
    public let itinerary: @MainActor (TripID) -> AnyView
    public let expenses: @MainActor (TripID) -> AnyView
    public let members: @MainActor (TripID) -> AnyView

    public init(
        itinerary: @escaping @MainActor (TripID) -> AnyView,
        expenses: @escaping @MainActor (TripID) -> AnyView,
        members: @escaping @MainActor (TripID) -> AnyView
    ) {
        self.itinerary = itinerary
        self.expenses = expenses
        self.members = members
    }
}

/// What the trip screens read and write; built by the App from `AppContainer` (use cases are built there).
public struct TripsDependencies {
    let trips: any TripRepository
    let members: any MembersRepository
    let auth: any AuthRepository
    let connectivity: any Connectivity
    let observeSync: ObserveSyncStateUseCase
    let observeList: ObserveTripListUseCase
    let createTrip: CreateTripUseCase
    let updateTrip: UpdateTripUseCase
    let previewDateChange: PreviewDateChangeUseCase
    let toggleFavorite: ToggleFavoriteUseCase
    let changeStatus: ChangeTripStatusUseCase
    let setArchived: SetTripArchivedUseCase
    let deleteTrip: DeleteTripUseCase
    let leaveTrip: LeaveTripUseCase
    let transferOwner: TransferOwnerUseCase
    let setFxRate: SetFxRateUseCase
    let getJoinLink: GetJoinLinkUseCase
    let tabs: TripTabsContent

    public init(
        trips: any TripRepository, members: any MembersRepository, auth: any AuthRepository, connectivity: any Connectivity,
        observeSync: ObserveSyncStateUseCase, observeList: ObserveTripListUseCase, createTrip: CreateTripUseCase,
        updateTrip: UpdateTripUseCase, previewDateChange: PreviewDateChangeUseCase, toggleFavorite: ToggleFavoriteUseCase,
        changeStatus: ChangeTripStatusUseCase,
        setArchived: SetTripArchivedUseCase, deleteTrip: DeleteTripUseCase, leaveTrip: LeaveTripUseCase,
        transferOwner: TransferOwnerUseCase, setFxRate: SetFxRateUseCase, getJoinLink: GetJoinLinkUseCase,
        tabs: TripTabsContent
    ) {
        self.trips = trips
        self.members = members
        self.auth = auth
        self.connectivity = connectivity
        self.observeSync = observeSync
        self.observeList = observeList
        self.createTrip = createTrip
        self.updateTrip = updateTrip
        self.previewDateChange = previewDateChange
        self.toggleFavorite = toggleFavorite
        self.changeStatus = changeStatus
        self.setArchived = setArchived
        self.deleteTrip = deleteTrip
        self.leaveTrip = leaveTrip
        self.transferOwner = transferOwner
        self.setFxRate = setFxRate
        self.getJoinLink = getJoinLink
        self.tabs = tabs
    }
}

/// Every navigation leaving a FeatureTrips screen; the App owns stacks and modals.
public struct TripsNavigation {
    public let openTrip: @MainActor (TripID) -> Void
    public let openCreateTrip: @MainActor () -> Void
    public let openEditTrip: @MainActor (TripID) -> Void
    public let openCalendar: @MainActor () -> Void
    /// SCR-031 scanner / paste-link screens (FeatureMembers).
    public let openJoinScan: @MainActor () -> Void
    public let openJoinLink: @MainActor () -> Void
    /// SCR-002 upgrade mode (FeatureAuth).
    public let openUpgrade: @MainActor () -> Void
    public let openHistory: @MainActor (TripID) -> Void
    public let openTripSettings: @MainActor (TripID) -> Void
    /// SCR-025 focused on the trip (FeatureSync).
    public let openSyncStatus: @MainActor (TripID) -> Void
    /// SCR-014 of the current user (leave refused because of a balance).
    public let openMyBalance: @MainActor (TripID, MemberID) -> Void
    /// Form finished creating: the App replaces the form with `.detail(id, showCreatedDialog: true)`.
    public let tripCreated: @MainActor (TripID) -> Void
    /// Back / dismiss (form cancel or saved, calendar back, detail back, settings back).
    public let close: @MainActor () -> Void
    /// Trip deleted, left or no longer accessible → back to Home.
    public let tripRemoved: @MainActor () -> Void

    public init(
        openTrip: @escaping @MainActor (TripID) -> Void,
        openCreateTrip: @escaping @MainActor () -> Void,
        openEditTrip: @escaping @MainActor (TripID) -> Void,
        openCalendar: @escaping @MainActor () -> Void,
        openJoinScan: @escaping @MainActor () -> Void,
        openJoinLink: @escaping @MainActor () -> Void,
        openUpgrade: @escaping @MainActor () -> Void,
        openHistory: @escaping @MainActor (TripID) -> Void,
        openTripSettings: @escaping @MainActor (TripID) -> Void,
        openSyncStatus: @escaping @MainActor (TripID) -> Void,
        openMyBalance: @escaping @MainActor (TripID, MemberID) -> Void,
        tripCreated: @escaping @MainActor (TripID) -> Void,
        close: @escaping @MainActor () -> Void,
        tripRemoved: @escaping @MainActor () -> Void
    ) {
        self.openTrip = openTrip
        self.openCreateTrip = openCreateTrip
        self.openEditTrip = openEditTrip
        self.openCalendar = openCalendar
        self.openJoinScan = openJoinScan
        self.openJoinLink = openJoinLink
        self.openUpgrade = openUpgrade
        self.openHistory = openHistory
        self.openTripSettings = openTripSettings
        self.openSyncStatus = openSyncStatus
        self.openMyBalance = openMyBalance
        self.tripCreated = tripCreated
        self.close = close
        self.tripRemoved = tripRemoved
    }
}

@MainActor @ViewBuilder
public func tripsView(_ route: TripsRoute, dependencies d: TripsDependencies, navigation: TripsNavigation) -> some View {
    switch route {
    case .list:
        TripListView(
            viewModel: TripListViewModel(observeList: d.observeList, toggleFavorite: d.toggleFavorite, trips: d.trips, auth: d.auth),
            navigation: navigation
        )
    case .calendar:
        TripCalendarView(viewModel: TripCalendarViewModel(trips: d.trips), navigation: navigation)
    case .form(let mode):
        TripFormView(
            viewModel: TripFormViewModel(
                mode: mode, trips: d.trips, auth: d.auth, connectivity: d.connectivity, createTrip: d.createTrip,
                updateTrip: d.updateTrip, previewDateChange: d.previewDateChange
            ),
            navigation: navigation
        )
    case .detail(let id, let tab, let showCreatedDialog):
        TripDetailView(
            viewModel: TripDetailViewModel(
                tripId: id, tab: tab, showCreatedDialog: showCreatedDialog, trips: d.trips, members: d.members,
                observeSync: d.observeSync, connectivity: d.connectivity, toggleFavorite: d.toggleFavorite,
                changeStatus: d.changeStatus, getJoinLink: d.getJoinLink
            ),
            tabs: d.tabs, navigation: navigation
        )
    case .settings(let id):
        TripSettingsView(
            viewModel: TripSettingsViewModel(
                tripId: id, trips: d.trips, members: d.members, observeSync: d.observeSync, connectivity: d.connectivity,
                changeStatus: d.changeStatus, setArchived: d.setArchived, deleteTrip: d.deleteTrip, leaveTrip: d.leaveTrip,
                transferOwner: d.transferOwner, setFxRate: d.setFxRate
            ),
            navigation: navigation
        )
    }
}
