import DesignSystem
import SwiftUI

/// SCR-003 "+" FAB menu (M3 Expressive): scan / paste link / create, the most frequent closest to the thumb.
struct FabMenuOverlay: View {
    let isOpen: Bool
    let onIntent: (TripListIntent) -> Void

    var body: some View {
        FabMenu(
            isOpen: isOpen, openLabel: tr("trl_fab_label"), closeLabel: tr("trl_fab_close"),
            items: [
                FabMenuItem(icon: Icon.scanQr, title: tr("trl_menu_scan")) { onIntent(.scanTapped) },
                FabMenuItem(icon: Icon.link, title: tr("trl_menu_link")) { onIntent(.pasteLinkTapped) },
                FabMenuItem(icon: Icon.add, title: tr("trl_menu_create")) { onIntent(.createTapped) },
            ],
            onToggle: { onIntent(isOpen ? .dismissFabMenu : .toggleFabMenu) }
        )
    }
}
