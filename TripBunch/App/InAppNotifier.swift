import CoreModel
import CoreModelUI
import DesignSystem
import FeatureTrips
import SwiftUI
import Sync
import UIKit

/// In-app banners (wireframe 14): one banner at a time for what other members just did (`InAppEvent` from the delta pull, or from
/// realtime for a new join request). A chat message of the trip whose banner is up merges into it; the trip whose chat room is on screen makes
/// no chat banner. Nothing while signed out or in the background.
@MainActor
final class InAppNotifier: ObservableObject {
    enum Destination {
        case chat(TripID)
        case expense(TripID, ExpenseID)
        case trip(TripID, TripTab)
    }

    @Published var message: InAppBannerMessage?
    /// Set by the chat room while it is on screen (`AppNavigator+Chat`).
    var visibleChatTripId: TripID?
    /// Messages in the chat banner on screen.
    private var chatCount = 0

    func run(
        _ events: AsyncStream<InAppEvent>, isSignedIn: @escaping @MainActor () -> Bool,
        open: @escaping @MainActor (Destination) -> Void
    ) async {
        for await event in events where isSignedIn() && UIApplication.shared.applicationState == .active {
            show(event, open: open)
        }
    }

    private func show(_ event: InAppEvent, open: @escaping @MainActor (Destination) -> Void) {
        let tripId = event.tripId
        let expenses = tr("ntf_subline", ["section": tr("ntf_section_expenses"), "trip": event.tripTitle])
        let tripOnly = tr("ntf_subline_trip", ["trip": event.tripTitle])
        let money = { (value: Money) in MoneyFormat.string(value) }
        let fresh = UUID().uuidString // any other event replaces the banner
        switch event.kind {
        case .chat(let senderId, let name, let text):
            guard tripId != visibleChatTripId else { return }
            let id = "chat:" + tripId.rawValue
            let subline = tr("ntf_subline", ["section": tr("ntf_section_chat"), "trip": event.tripTitle])
            if message?.id == id {
                chatCount += 1
                message = InAppBannerMessage(
                    id: id, lead: .icon(Icon.chat, .primary), title: tr("ntf_chat_many", ["n": String(chatCount)]),
                    subline: subline, body: tr("ntf_chat_many_body", ["name": name, "text": text])
                ) { open(.chat(tripId)) }
            } else {
                chatCount = 1
                message = InAppBannerMessage(
                    id: id, lead: .avatar(name: name, seed: senderId.rawValue), title: name, subline: subline, body: text
                ) { open(.chat(tripId)) }
            }
        case .expenseCreated(let expenseId, let actor, let title, let amount, let share):
            message = InAppBannerMessage(
                id: fresh, lead: .icon(Icon.receiptLong, .primary), title: tr("ntf_expense_created", ["name": actor]),
                subline: expenses,
                body: tr("ntf_expense_created_body", ["title": title, "amount": money(amount), "share": money(share)])
            ) { open(.expense(tripId, expenseId)) }
        case .tripEnded(let owner, let outcome):
            let body = switch outcome {
            case .owe(let name, let amount): tr("ntf_trip_ended_owe", ["name": name, "amount": money(amount)])
            case .oweTotal(let amount): tr("ntf_trip_ended_owe_total", ["amount": money(amount)])
            case .receive(let amount): tr("ntf_trip_ended_receive", ["amount": money(amount)])
            case .clear: tr("ntf_trip_ended_clear")
            }
            message = InAppBannerMessage(
                id: fresh, lead: .icon(Icon.flag, .warning), title: tr("ntf_trip_ended", ["name": owner]),
                subline: expenses, body: body, actionTitle: tr("ntf_action_view_payments")
            ) { open(.trip(tripId, .expenses)) }
        case .paidToMe(let from, let amount):
            message = InAppBannerMessage(
                id: fresh, lead: .icon(Icon.wallet, .success), title: tr("ntf_paid", ["name": from, "amount": money(amount)]),
                subline: expenses, body: tr("ntf_paid_body")
            ) { open(.trip(tripId, .expenses)) }
        case .tripSettled:
            message = InAppBannerMessage(
                id: fresh, lead: .icon(Icon.checkCircle, .success), title: tr("ntf_settled"), subline: tripOnly,
                body: tr("ntf_settled_body")
            ) { open(.trip(tripId, .itinerary)) }
        case .tripArchived(let owner):
            message = InAppBannerMessage(
                id: fresh, lead: .icon(Icon.archive, .muted), title: tr("ntf_archived", ["name": owner]), subline: tripOnly,
                body: tr("ntf_archived_body")
            ) { open(.trip(tripId, .itinerary)) }
        case .joinRequested(let name, let claimName, let newName):
            let body = claimName.map { tr("ntf_join_requested_claim", ["name": $0]) }
                ?? tr("ntf_join_requested_new", ["name": newName ?? name])
            message = InAppBannerMessage(
                id: fresh, lead: .icon(Icon.userAdd, .primary), title: tr("ntf_join_requested", ["name": name]),
                subline: tr("ntf_subline", ["section": tr("ntf_section_members"), "trip": event.tripTitle]), body: body,
                actionTitle: tr("ntf_action_view_request")
            ) { open(.trip(tripId, .members)) }
        }
    }
}

/// The banner layer over the signed-in UI (RootView).
/// ponytail: lives in the main window, so a presented sheet / cover hides it; host it in an overlay UIWindow if
/// banners must show over sheets too.
struct InAppBannerLayer: View {
    @ObservedObject var notifier: InAppNotifier

    var body: some View { InAppBannerHost(message: $notifier.message) }
}

extension AppNavigator {
    /// Banner tapped: the event's screen on the Home tab, every modal closed.
    func openBanner(_ destination: InAppNotifier.Destination) {
        [app.homeRouter, app.statsRouter, app.settingsRouter].forEach { $0.dismissModal() }
        app.selectedTab = .home
        switch destination {
        case .chat(let tripId): showTrip(tripId, tab: .itinerary, openChat: true, from: app.homeRouter)
        case .expense(let tripId, let expenseId): app.homeRouter.push(.expense(.detail(tripId, expenseId)))
        case .trip(let tripId, let tab): showTrip(tripId, tab: tab, from: app.homeRouter)
        }
    }
}
