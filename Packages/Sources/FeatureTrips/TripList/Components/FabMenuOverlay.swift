import DesignSystem
import SwiftUI

/// SCR-003 "+" button: scrim + menu (scan / paste link / create) above the button, which turns into "×".
struct FabMenuOverlay: View {
    let isOpen: Bool
    let onIntent: (TripListIntent) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if isOpen {
                AppColor.scrim
                    .ignoresSafeArea()
                    .onTapGesture { onIntent(.dismissFabMenu) }
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
            VStack(alignment: .trailing, spacing: Spacing.md) {
                if isOpen {
                    menu.transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: .bottomTrailing).combined(with: .opacity))
                }
                IconFab(accessibilityLabel: tr(isOpen ? "trl_fab_close" : "trl_fab_label"), isOpen: isOpen) {
                    onIntent(.toggleFabMenu)
                }
            }
            .padding(.trailing, Spacing.lg)
            .padding(.bottom, Spacing.xl)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isOpen)
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            item(Icon.scanQr, tr("trl_menu_scan"), tr("trl_menu_scan_sub"), isPrimary: false) { onIntent(.scanTapped) }
            item(Icon.link, tr("trl_menu_link"), tr("trl_menu_link_sub"), isPrimary: false) { onIntent(.pasteLinkTapped) }
            RowDivider()
            item(Icon.add, tr("trl_menu_create"), tr("trl_menu_create_sub"), isPrimary: true) { onIntent(.createTapped) }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: 300)
        .background(AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.md))
        .shadow(color: .black.opacity(0.2), radius: 14, y: 8)
    }

    private func item(_ icon: String, _ title: String, _ subtitle: String, isPrimary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                if isPrimary {
                    // "Tạo trip mới" tile on the primary colour (most frequent action, closest to the thumb).
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppColor.onPrimary)
                        .frame(width: 32, height: 32)
                        .background(AppColor.primary, in: RoundedRectangle(cornerRadius: Radius.icon))
                } else {
                    IconTile(icon)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).typeStyle(.bodyStrong).foregroundStyle(AppColor.onSurface)
                    Text(subtitle).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: TouchTarget.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
