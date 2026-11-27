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

public struct TripsDependencies {
    let trips: any TripRepository
    let tripDays: any TripDaysRepository
    let members: any MembersRepository
    let auth: any AuthRepository
    let observeSync: ObserveSyncStateUseCase
    let connectivity: any Connectivity
    let tabs: TripTabsContent

    public init(
        trips: any TripRepository, tripDays: any TripDaysRepository, members: any MembersRepository, auth: any AuthRepository,
        observeSync: ObserveSyncStateUseCase, connectivity: any Connectivity, tabs: TripTabsContent
    ) {
        self.trips = trips
        self.tripDays = tripDays
        self.members = members
        self.auth = auth
        self.observeSync = observeSync
        self.connectivity = connectivity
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
public func tripsView(_ route: TripsRoute, dependencies: TripsDependencies, navigation: TripsNavigation) -> some View {
    switch route {
    case .list:
        TripListView(viewModel: TripListViewModel(dependencies: dependencies), navigation: navigation)
    case .calendar:
        TripCalendarView(viewModel: TripCalendarViewModel(trips: dependencies.trips), navigation: navigation)
    case .form(let mode):
        TripFormView(viewModel: TripFormViewModel(mode: mode, dependencies: dependencies), navigation: navigation)
    case .detail(let id, let tab, let showCreatedDialog):
        TripDetailView(
            viewModel: TripDetailViewModel(tripId: id, tab: tab, showCreatedDialog: showCreatedDialog, dependencies: dependencies),
            tabs: dependencies.tabs, navigation: navigation
        )
    case .settings(let id):
        TripSettingsView(viewModel: TripSettingsViewModel(tripId: id, dependencies: dependencies), navigation: navigation)
    }
}
