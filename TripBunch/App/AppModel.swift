import AppComposition
import CoreModel
import CoreModelUI
import DesignSystem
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
import SwiftUI
import TripDomain
import UserDomain

/// Root UI state: session, force-update gate, theme, selected tab, invite link waiting to be opened.
@MainActor
final class AppModel: ObservableObject {
    enum Tab: Hashable { case home, stats, settings }
    enum Session: Equatable { case loading, signedOut, signedIn }

    @Published private(set) var session: Session = .loading
    @Published private(set) var forceUpdate = false
    @Published private(set) var colorScheme: ColorScheme?
    @Published var selectedTab: Tab = .home
    /// Token from a Universal Link / QR scanned with the system camera (`/i/{token}`).
    @Published var pendingInviteToken: String?

    let homeRouter = Router()
    let statsRouter = Router()
    let settingsRouter = Router()
    let onboardingRouter = Router()

    private let container: AppContainer
    #if DEBUG
    private var debugScreenOpened = false
    #endif

    init(container: AppContainer) { self.container = container }

    func observe() async {
        async let session: Void = observeSession()
        async let gate: Void = observeForceUpdate()
        async let theme: Void = observeTheme()
        _ = await (session, gate, theme)
    }

    func handle(url: URL) {
        if let token = container.inviteLinks.token(in: url.absoluteString) { pendingInviteToken = token }
    }

    private func observeSession() async {
        for await user in container.auth.observeSession() {
            let next: Session = user == nil ? .signedOut : .signedIn
            if next != session {
                // A new session starts from clean stacks (SCR-024 logout / SCR-001 → Home).
                [homeRouter, statsRouter, settingsRouter, onboardingRouter].forEach {
                    $0.dismissModal()
                    $0.path.removeAll()
                }
                selectedTab = .home
            }
            session = next
            #if DEBUG
            openDebugScreen()
            #endif
        }
    }

    private func observeForceUpdate() async {
        for await flag in container.user.observeForceUpdate() { forceUpdate = flag }
    }

    private func observeTheme() async {
        for await theme in container.user.observeTheme() {
            colorScheme = switch theme {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }
}

#if DEBUG
extension AppModel {
    /// Design QA only: `-debugScreen preview:<File>.<Preview>` shows one stateful preview of a feature module
    /// (generated `*DebugCatalog`) instead of the app.
    static var debugPreview: AnyView? {
        guard let key = UserDefaults.standard.string(forKey: "debugScreen"), key.hasPrefix("preview:") else { return nil }
        let name = String(key.dropFirst("preview:".count))
        // `-debugOffset N`: lay the screen out N pt taller and shift it up, to see what is below the fold.
        let offset = CGFloat(UserDefaults.standard.double(forKey: "debugOffset"))
        guard let view = catalogView(name) else { return nil }
        guard offset > 0 else { return view }
        return AnyView(GeometryReader { proxy in
            view.frame(height: proxy.size.height + offset).offset(y: -offset)
        }.ignoresSafeArea(edges: .bottom))
    }

    private static func catalogView(_ name: String) -> AnyView? {
        let catalogs: [@MainActor (String) -> AnyView?] = [
            FeatureTripsDebugCatalog.view, FeatureItineraryDebugCatalog.view, FeatureExpenseDebugCatalog.view,
            FeatureMembersDebugCatalog.view, FeatureAuthDebugCatalog.view, FeatureSettingsDebugCatalog.view,
            FeatureStatsDebugCatalog.view, FeatureHistoryDebugCatalog.view, FeatureSyncDebugCatalog.view,
            FeatureUpdateDebugCatalog.view, CoreModelUIDebugCatalog.view, DesignSystemDebugCatalog.view,
        ]
        return catalogs.lazy.compactMap { $0(name) }.first
    }

    /// Design QA only: launch with `-debugScreen <key>` to open one screen on the sample data (never in release).
    fileprivate func openDebugScreen() {
        guard !debugScreenOpened, let key = UserDefaults.standard.string(forKey: "debugScreen") else { return }
        debugScreenOpened = true
        typealias D = PlaceholderSeed.DaLat
        let home = homeRouter
        switch key {
        case "signedOut", "signIn", "guest":
            Task {
                try? await container.auth.logout(allDevices: false)
                if key == "signIn" { onboardingRouter.push(.auth(.signIn(.signIn))) }
                if key == "guest" { _ = try? await container.auth.startGuest(displayName: "Khách") }
            }
        case "calendar": home.push(.trips(.calendar))
        case "stats": selectedTab = .stats
        case "settings": selectedTab = .settings
        case "create": home.present(.trips(.form(.create)))
        case "created": home.push(.trips(.detail(D.trip, tab: .itinerary, showCreatedDialog: true)))
        case "expenses": home.push(.trips(.detail(D.trip, tab: .expenses)))
        case "itinerary": home.push(.trips(.detail(D.trip, tab: .itinerary)))
        case "members": home.push(.trips(.detail(D.trip, tab: .members)))
        case "settling": home.push(.trips(.detail(PlaceholderSeed.NhaTrang.trip, tab: .expenses)))
        case "archived": home.push(.trips(.detail(PlaceholderSeed.Sapa.trip, tab: .expenses)))
        case "planning": home.push(.trips(.detail(PlaceholderSeed.PhuQuoc.trip, tab: .itinerary)))
        case "wishlist": home.push(.itinerary(.wishlist(D.trip)))
        case "place": home.push(.itinerary(.place(D.trip, PlaceID("place-dalat-peak"))))
        case "addItem": home.present(.itinerary(.addItem(D.trip, dayId: D.day2)))
        case "budgetItem": home.present(.itinerary(.editItem(D.trip, PlaceID("place-dalat-bus"))))
        case "expenseForm": home.present(.expense(.form(D.trip, expenseId: nil, prefill: nil)))
        case "expenseDetail": home.push(.expense(.detail(D.trip, ExpenseID("exp-dalat-seafood"))))
        case "balance": home.push(.expense(.balance(D.trip, D.minh)))
        case "expenseStats": home.push(.expense(.stats(D.trip)))
        case "planned": home.present(.expense(.plannedBudget(D.trip, dayId: nil)))
        case "scan": home.present(.members(.scan))
        case "pasteLink": home.present(.members(.pasteLink))
        case "join": home.present(.members(.join(token: "hoiAn2026InviteToken01")))
        case "joinExpired": home.present(.members(.join(token: "expiredToken01")))
        case "tripSettings": home.push(.trips(.settings(D.trip)))
        case "history": home.push(.history(.history(D.trip)))
        case "sync": home.push(.sync(.status(focusTrip: nil)))
        case "upgrade": selectedTab = .settings; settingsRouter.present(.auth(.signIn(.upgrade)))
        default: break
        }
    }
}
#endif
