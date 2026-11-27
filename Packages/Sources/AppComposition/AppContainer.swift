import CoreModel
import Foundation
import ExpenseData
import ExpenseDomain
import HistoryData
import HistoryDomain
import ItineraryData
import ItineraryDomain
import SettlementData
import SettlementDomain
import Sync
import TripData
import TripDomain
import UserData
import UserDomain

/// Composition root (ADR-014 §2.4): data builders → repositories → use cases, by constructor injection.
/// The only module that sees the Data modules; the app target hands these values to the feature dependency structs.
/// ponytail: hand-written graph; move to a container when it gets hard to read.
@MainActor
public final class AppContainer {
    public let environment: AppEnvironment
    public let inviteLinks: InviteLinkParser
    public let connectivity: any Connectivity
    public let identity: any IdentityProvider
    public let outbox: PlaceholderOutbox

    public let auth: any AuthRepository
    public let user: any UserRepository
    public let trips: any TripRepository
    public let members: any MembersRepository
    public let join: any JoinRepository
    public let itinerary: any ItineraryRepository
    /// Same in-memory store as `itinerary`, seen by trip date changes (FR-MAP-01).
    public let tripDays: any TripDaysRepository
    public let expenses: any ExpenseRepository
    public let settlements: any SettlementRepository
    public let history: any HistoryRepository

    public init(environment: AppEnvironment) {
        self.environment = environment
        inviteLinks = InviteLinkParser(webBaseURL: environment.webBaseURL)
        connectivity = NetworkConnectivity()
        identity = PlaceholderIdentityProvider()
        outbox = PlaceholderOutbox()
        let userData = makeUserData()
        auth = userData.auth
        user = userData.user
        let tripData = makeTripData(outbox: outbox, webBaseURL: environment.webBaseURL)
        trips = tripData.trips
        members = tripData.members
        join = tripData.join
        let itineraryStore = makeItineraryRepository(outbox: outbox)
        itinerary = itineraryStore
        tripDays = itineraryStore
        expenses = makeExpenseRepository(outbox: outbox)
        settlements = makeSettlementRepository()
        history = makeHistoryRepository()
    }

    // MARK: Cross-feature use cases

    public lazy var observeSyncState = ObserveSyncStateUseCase(repository: outbox)
    public lazy var observeBalances = ObserveBalancesUseCase(
        trips: trips, members: members, expenses: expenses, settlements: settlements
    )

    // MARK: Build info

    public var appVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
    public var buildNumber: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "" }
    /// TODO(setup): real App Store id once the app record exists.
    public let appStoreURL = URL(string: "itms-apps://apps.apple.com/app/id0000000000") ?? URL(fileURLWithPath: "/")
    public let supportEmail = "capybanana.dev@gmail.com"
}
