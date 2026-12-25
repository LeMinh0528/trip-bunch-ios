import ChatData
import ChatDomain
import CoreModel
import Database
import Foundation
import ExpenseData
import ExpenseDomain
import HistoryData
import HistoryDomain
import ItineraryData
import ItineraryDomain
import NetworkClient
import PrepData
import PrepDomain
import SettlementData
import SettlementDomain
import Sync
import TripData
import TripDomain
import UIKit
import UserData
import UserDomain

/// Composition root (ADR-014 §2.4): data builders → repositories (here) → use cases (`AppContainer+UseCases`), by
/// constructor injection. The only module that sees the Data modules, and the only place that builds a use case;
/// the app target hands these values to the feature dependency structs.
/// ponytail: hand-written graph; move to a container when it gets hard to read.
@MainActor
public final class AppContainer {
    public let environment: AppEnvironment
    public let inviteLinks: InviteLinkParser
    public let connectivity: any Connectivity
    public let identity: any IdentityProvider
    /// Outbox + delta pull (MOBILE §2.1); `SyncRepository` for SCR-025.
    let outbox: SyncEngine
    private let database: AppDatabase
    private let realtime: RealtimeClient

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
    public let chat: any ChatRepository
    /// Thẻ Chuẩn bị (SCR-036).
    public let prep: any PrepRepository

    public init(environment: AppEnvironment) {
        self.environment = environment
        inviteLinks = InviteLinkParser(webBaseURL: environment.webBaseURL)
        connectivity = NetworkConnectivity()
        identity = GoogleIdentityProvider()
        // One API client (generated from openapi.yaml) and one Keychain session for every Data module that talks to the backend.
        let api = APIClient(
            baseURL: environment.apiBaseURL,
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
        )
        // One GRDB file; every Data module with synced tables registers its SyncHandler.
        database = AppDatabase.openDefault()
        outbox = SyncEngine(database: database, api: api, handlers: [
            makeTripSyncHandler(), makeItinerarySyncHandler(), makeExpenseSyncHandler(), makeSettlementSyncHandler(),
            makeChatSyncHandler(), makePrepSyncHandler(),
        ])
        realtime = RealtimeClient(api: api, database: database, engine: outbox)
        let userData = makeUserData(api: api)
        auth = userData.auth
        user = userData.user
        let tripData = makeTripData(api: api, database: database, sync: outbox)
        trips = tripData.trips
        members = tripData.members
        join = tripData.join
        let itineraryStore = makeItineraryRepository(api: api, database: database, sync: outbox)
        itinerary = itineraryStore
        tripDays = itineraryStore
        expenses = makeExpenseRepository(api: api, database: database, sync: outbox)
        settlements = makeSettlementRepository(api: api, database: database, sync: outbox)
        history = makeHistoryRepository(api: api, database: database)
        chat = makeChatRepository(api: api, database: database, sync: outbox)
        prep = makePrepRepository(database: database, sync: outbox)
    }

    // MARK: Sync triggers (MOBILE §2.1 "Kích hoạt")

    /// Runs for the app's lifetime: keeps the local DB owned by the signed-in user, and syncs on sign-in, when the
    /// network comes back and when the app returns to the foreground. Writes kick their own queue.
    public func runSync() async {
        async let session: Void = {
            var last: String??
            for await user in self.auth.observeSession() where user?.id.rawValue != last {
                last = user?.id.rawValue
                try? self.database.resetIfOwnerChanged(userId: user?.id.rawValue)
                await self.realtime.setSignedIn(user != nil)
                if user != nil { await self.syncNow() }
            }
        }()
        async let network: Void = {
            var wasOnline = true
            for await online in self.connectivity.observeIsOnline() {
                if online && !wasOnline { await self.syncNow() }
                wasOnline = online
            }
        }()
        async let foreground: Void = {
            for await _ in NotificationCenter.default.notifications(named: UIApplication.willEnterForegroundNotification) {
                await self.realtime.setForeground(true)
                await self.syncNow()
            }
        }()
        // The socket only lives in the foreground (FR-SYNC-07); background sync is the BGTask.
        async let background: Void = {
            for await _ in NotificationCenter.default.notifications(named: UIApplication.didEnterBackgroundNotification) {
                await self.realtime.setForeground(false)
            }
        }()
        // Expired session (error-states §4.1): socket off, outbox paused; back on and synced once signed in again
        // (another user: the old data is wiped before the socket can flush its outbox).
        async let restored: Void = {
            var wasExpired = false
            for await alert in self.auth.observeSessionAlert() where (alert == .expired) != wasExpired {
                wasExpired = alert == .expired
                if !wasExpired { await self.resetIfOwnerChanged() }
                await self.realtime.setSignedIn(!wasExpired)
                if !wasExpired { await self.syncNow() }
            }
        }()
        _ = await (session, network, foreground, background, restored)
    }

    /// Trip list from the server, then every queue sent and every trip pulled (also the background task).
    public func syncNow() async {
        // Every trigger (sign-in, expiry lifted, network, foreground, BGTask) first makes the local data belong to the
        // session user: after an account switch the old outbox must never be sent with the new account's tokens.
        await resetIfOwnerChanged()
        try? await trips.refresh()
        await outbox.syncAll()
        await itinerary.locatePending() // places saved offline get their pin (SCR-007), then sync as an edit
    }

    /// Wipes the local data (outbox included) when it belongs to another user than the session's.
    private func resetIfOwnerChanged() async {
        for await user in auth.observeSession() {
            try? database.resetIfOwnerChanged(userId: user?.id.rawValue)
            break
        }
    }

    /// In-app banner input (wireframe 14): what other members just did, after each delta pull.
    public func observeInAppEvents() -> AsyncStream<InAppEvent> { outbox.observeInAppEvents() }

    // MARK: Build info

    public var appVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
    public var buildNumber: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "" }
    public var osVersion: String { "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)" }
    public var deviceModel: String { UIDevice.current.model }
    /// TODO(setup): real App Store id (App Store Connect → App Information → Apple ID) once the app record exists.
    public let appStoreID = "0000000000"
    public var appStoreURL: URL { URL(string: "itms-apps://apps.apple.com/app/id\(appStoreID)") ?? URL(fileURLWithPath: "/") }
    public let supportEmail = "capybanana.dev@gmail.com"
}
