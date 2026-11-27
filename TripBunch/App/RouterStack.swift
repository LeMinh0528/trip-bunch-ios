import CoreModelUI
import DesignSystem
import FeatureMembers
import SwiftUI

/// A NavigationStack driven by a `Router`, presenting its modals (each with its own stack).
struct RouterStack: View {
    @ObservedObject var router: Router
    let root: AnyView
    let navigator: AppNavigator

    var body: some View {
        NavigationStack(path: $router.path) {
            // `.editor`: pushed screens show the back arrow without the previous title (wireframe `.bar`).
            root.navigationDestination(for: AppRoute.self) { navigator.view($0, router: router).toolbarRole(.editor) }
        }
        .sheet(item: $router.sheet, onDismiss: { router.runModalDismissAction() }) { item in
            ModalContent(item: item, navigator: navigator).fullHeightSheet()
        }
        .fullScreenCover(item: $router.cover, onDismiss: { router.runModalDismissAction() }) { item in
            ModalContent(item: item, navigator: navigator)
        }
    }
}

private struct ModalContent: View {
    let item: ModalItem
    let navigator: AppNavigator

    var body: some View {
        switch item.content {
        case .route(let route):
            RouterStack(router: item.router, root: navigator.view(route, router: item.router), navigator: navigator)
        case .qr(let payload):
            QrCodeScreen(
                url: payload.url, tripTitle: payload.tripTitle, icon: payload.icon, color: payload.color,
                dates: payload.dates, onClose: { item.router.parent?.dismissModal() }
            )
        }
    }
}
