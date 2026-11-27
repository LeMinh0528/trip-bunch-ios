import AppComposition
import CoreModel
import ExpenseDomain
import FeatureAuth
import FeatureExpense
import FeatureHistory
import FeatureItinerary
import FeatureMembers
import FeatureSettings
import FeatureStats
import FeatureSync
import FeatureTrips
import FeatureUpdate
import HistoryDomain
import ItineraryDomain
import SwiftUI
import Sync
import TripDomain
import UserDomain

/// Feature dependency structs built from the container (constructor injection).
extension AppNavigator {
    var authDependencies: AuthDependencies {
        AuthDependencies(
            startGuest: StartGuestSessionUseCase(auth: container.auth),
            signIn: SignInWithGoogleUseCase(auth: container.auth, identity: container.identity),
            upgrade: UpgradeGuestUseCase(auth: container.auth, identity: container.identity),
            connectivity: container.connectivity
        )
    }

    func tripsDependencies(_ router: Router) -> TripsDependencies {
        TripsDependencies(
            trips: container.trips, tripDays: container.tripDays, members: container.members, auth: container.auth,
            observeSync: container.observeSyncState, connectivity: container.connectivity,
            tabs: TripTabsContent(
                itinerary: { tripId in view(.itinerary(.tab(tripId)), router: router) },
                expenses: { tripId in view(.expense(.tab(tripId)), router: router) },
                members: { tripId in view(.members(.tab(tripId)), router: router) }
            )
        )
    }

    var itineraryDependencies: ItineraryDependencies {
        let c = container
        return ItineraryDependencies(
            observeItinerary: ObserveItineraryUseCase(trips: c.trips, members: c.members, itinerary: c.itinerary),
            savePlace: SavePlaceUseCase(itinerary: c.itinerary),
            deletePlace: DeletePlaceUseCase(itinerary: c.itinerary),
            movePlace: MovePlaceUseCase(itinerary: c.itinerary),
            scheduleWishlist: ScheduleWishlistItemsUseCase(itinerary: c.itinerary),
            toggleVote: TogglePlaceVoteUseCase(itinerary: c.itinerary),
            addDay: AddTripDayUseCase(itinerary: c.itinerary),
            itinerary: c.itinerary, trips: c.trips, members: c.members, connectivity: c.connectivity
        )
    }

    var expenseDependencies: ExpenseDependencies {
        ExpenseDependencies(
            trips: container.trips, members: container.members, expenses: container.expenses,
            settlements: container.settlements, itinerary: container.itinerary, connectivity: container.connectivity
        )
    }

    var membersDependencies: MembersDependencies {
        let c = container
        return MembersDependencies(
            trips: c.trips, members: c.members, connectivity: c.connectivity, inviteLinks: c.inviteLinks,
            addPlaceholder: AddPlaceholderUseCase(members: c.members),
            setNickname: SetNicknameUseCase(members: c.members),
            removeMember: RemoveMemberUseCase(members: c.members),
            unassignMember: UnassignMemberUseCase(members: c.members),
            mergePlaceholder: MergePlaceholderUseCase(members: c.members),
            approveRequest: ApproveJoinRequestUseCase(members: c.members),
            rejectRequest: RejectJoinRequestUseCase(members: c.members),
            getJoinLink: GetJoinLinkUseCase(trips: c.trips),
            previewJoin: PreviewJoinUseCase(join: c.join),
            sendJoinRequest: SendJoinRequestUseCase(join: c.join),
            cancelJoinRequest: CancelJoinRequestUseCase(join: c.join)
        )
    }

    var historyDependencies: HistoryDependencies {
        HistoryDependencies(
            loadHistory: LoadHistoryUseCase(history: container.history), trips: container.trips,
            members: container.members, connectivity: container.connectivity
        )
    }

    var statsDependencies: StatsDependencies {
        StatsDependencies(getMySpending: GetMySpendingUseCase(expenses: container.expenses), connectivity: container.connectivity)
    }

    var syncDependencies: SyncDependencies {
        SyncDependencies(
            observeState: container.observeSyncState, discard: DiscardSyncItemUseCase(repository: container.outbox),
            trips: container.trips, connectivity: container.connectivity
        )
    }

    var settingsDependencies: SettingsDependencies {
        let c = container
        return SettingsDependencies(
            auth: c.auth, user: c.user,
            updateDisplayName: UpdateDisplayNameUseCase(users: c.user),
            updateDefaultCurrency: UpdateDefaultCurrencyUseCase(users: c.user),
            logout: LogoutUseCase(auth: c.auth),
            deleteAccount: DeleteAccountUseCase(auth: c.auth, identity: c.identity),
            deleteGuestData: DeleteGuestDataUseCase(auth: c.auth),
            requestExport: RequestDataExportUseCase(users: c.user),
            setTheme: SetThemeUseCase(users: c.user),
            observeSyncState: c.observeSyncState, connectivity: c.connectivity,
            appVersion: c.appVersion, buildNumber: c.buildNumber, supportEmail: c.supportEmail
        )
    }

    var updateDependencies: UpdateDependencies { UpdateDependencies(appStoreURL: container.appStoreURL) }
}
