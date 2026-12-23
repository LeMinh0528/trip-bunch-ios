// Design QA launch arguments (DEBUG builds only): `-debugScreen <key>` opens one screen on the sample data,
// `-debugScreen preview:<File>.<Preview>` shows one generated preview state (see scripts/gen_catalog.py).
import AppComposition
import CoreModel
import CoreModelUI
import DesignSystem
import FeatureAuth
import FeatureChat
import FeatureExpense
import FeatureHistory
import FeatureItinerary
import FeatureMembers
import FeatureSettings
import FeatureStats
import FeatureSync
import FeatureTrips
import FeatureUpdate
import Fixtures
import SwiftUI
import TripDomain
import UserDomain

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
            // gen_catalog:begin
            DesignSystemDebugCatalog.view,
            CoreModelUIDebugCatalog.view,
            FeatureAuthDebugCatalog.view,
            FeatureChatDebugCatalog.view,
            FeatureExpenseDebugCatalog.view,
            FeatureHistoryDebugCatalog.view,
            FeatureItineraryDebugCatalog.view,
            FeatureMembersDebugCatalog.view,
            FeatureSettingsDebugCatalog.view,
            FeatureStatsDebugCatalog.view,
            FeatureSyncDebugCatalog.view,
            FeatureTripsDebugCatalog.view,
            FeatureUpdateDebugCatalog.view,
            // gen_catalog:end
        ]
        return catalogs.lazy.compactMap { $0(name) }.first
    }

    /// Set once the `-debugScreen` key was handled (the session stream emits again on every login change).
    private static var debugScreenOpened = false

    /// Design QA only: launch with `-debugScreen <key>` to open one screen on the sample data (never in release).
    func openDebugScreen() {
        guard !Self.debugScreenOpened, let key = UserDefaults.standard.string(forKey: "debugScreen") else { return }
        Self.debugScreenOpened = true
        typealias D = PlaceholderSeed.DaLat
        let home = homeRouter
        switch key {
        case "signedOut", "signIn", "guest":
            Task {
                try? await container.auth.logout(allDevices: false)
                if key == "signIn" { markOnboardingSeen() }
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
