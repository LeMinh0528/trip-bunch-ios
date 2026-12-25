import FeatureAuth
import FeatureExpense
import FeatureHistory
import FeatureItinerary
import FeatureMembers
import FeatureStats
import FeatureSync
import FeatureTrips
import SwiftUI

/// Every screen the App can push or present; wraps the public route enums of the features.
enum AppRoute: Hashable {
    case auth(AuthRoute)
    case trips(TripsRoute)
    case itinerary(ItineraryRoute)
    case expense(ExpenseRoute)
    case members(MembersRoute)
    case history(HistoryRoute)
    case stats(StatsRoute)
    case sync(SyncRoute)

    /// How a route is shown when presented: forms and pickers as full-height sheets, camera/QR full screen.
    var presentation: ModalItem.Style {
        switch self {
        case .members(.scan), .members(.pasteLink), .members(.join), .itinerary(.map): .cover
        default: .sheet
        }
    }
}

/// A presented route (with its own stack) or the full-screen QR.
struct ModalItem: Identifiable {
    enum Style { case sheet, cover }
    enum Content {
        case route(AppRoute)
        case qr(InviteQrPayload)
    }

    let id = UUID()
    let content: Content
    let router: Router
    let style: Style
}

/// Navigation state of one stack: push path + one modal. Modals get a child router whose `parent` presented it.
@MainActor
final class Router: ObservableObject {
    @Published var path: [AppRoute] = []
    @Published var sheet: ModalItem?
    @Published var cover: ModalItem?
    let parent: Router?
    /// Runs once the current modal is gone (e.g. re-queue a rejected sync item after its draft was edited).
    private var modalDismissAction: (@MainActor () -> Void)?

    init(parent: Router? = nil) { self.parent = parent }

    /// The tab router at the bottom of the modal chain.
    var base: Router { parent?.base ?? self }

    func push(_ route: AppRoute) { path.append(route) }

    func present(_ route: AppRoute, onDismiss: (@MainActor () -> Void)? = nil) {
        let item = ModalItem(content: .route(route), router: Router(parent: self), style: route.presentation)
        modalDismissAction = onDismiss
        if item.style == .cover { cover = item } else { sheet = item }
    }

    func presentQr(_ payload: InviteQrPayload) {
        cover = ModalItem(content: .qr(payload), router: Router(parent: self), style: .cover)
    }

    func runModalDismissAction() {
        let action = modalDismissAction
        modalDismissAction = nil
        action?()
    }

    func dismissModal() {
        sheet = nil
        cover = nil
    }

    /// Back for a pushed screen, dismiss for the root of a modal.
    func close() {
        if !path.isEmpty { path.removeLast() } else { parent?.dismissModal() }
    }

    /// Leaves every modal of this tab and pushes `route` on the tab stack.
    func pushOnBase(_ route: AppRoute) {
        let base = base
        base.dismissModal()
        base.path.append(route)
    }

    /// Back to the tab root, closing every modal.
    func popBaseToRoot() {
        let base = base
        base.dismissModal()
        base.path.removeAll()
    }

    /// Inside a modal, swap the flow in place (SCR-031 scan ⇄ link ⇄ join): Back still returns to the presenter.
    func replaceModal(with route: AppRoute) {
        guard let parent else {
            present(route)
            return
        }
        let item = ModalItem(content: .route(route), router: Router(parent: parent), style: route.presentation)
        // Same style: assigning the new item swaps it in place; otherwise close the old one first.
        if item.style == .cover { parent.sheet = nil; parent.cover = item } else { parent.cover = nil; parent.sheet = item }
    }
}
