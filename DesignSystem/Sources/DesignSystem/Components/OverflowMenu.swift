import SwiftUI

private typealias M = Tokens.Component.Menu

/// One entry of the ⋯ menu.
public struct OverflowMenuItem: Identifiable {
    public let id: String
    public let icon: String
    public let title: String
    public let isDestructive: Bool
    /// Drawn dimmed but still tappable, so the action can say why (e.g. a snackbar with the reason).
    public let isDisabled: Bool
    /// An outline-variant line under this item (wireframe `.menu.pop > hr`).
    public let hasDividerBelow: Bool
    public let action: () -> Void

    public init(
        icon: String, title: String, isDestructive: Bool = false, isDisabled: Bool = false, hasDividerBelow: Bool = false,
        action: @escaping () -> Void
    ) {
        id = title
        self.icon = icon
        self.title = title
        self.isDestructive = isDestructive
        self.isDisabled = isDisabled
        self.hasDividerBelow = hasDividerBelow
        self.action = action
    }
}

/// ⋯ button of a top app bar that opens the TripBunch menu (DESIGN "Menu ⋯"): white card, 20pt corners, 6pt
/// padding, ≥ 232pt wide, deep teal shadow; 52pt items, 14pt corners, 2pt apart, each with a 34pt round
/// secondary-container icon tile. Opens under the top bar at the trailing edge.
public struct OverflowMenuButton: View {
    private let accessibilityLabel: String
    private let items: [OverflowMenuItem]
    @State private var isOpen = Self.opensForDesignQA
    /// The chosen item's action, run once the menu is gone (a sheet cannot present while the menu cover is up).
    @State private var pendingAction: (() -> Void)?

    /// DEBUG only: launch with `-debugMenuOpen YES` to show the ⋯ menu open (design QA screenshots).
    private static var opensForDesignQA: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "debugMenuOpen")
        #else
        false
        #endif
    }

    public init(accessibilityLabel: String = tr("action_more"), items: [OverflowMenuItem]) {
        self.accessibilityLabel = accessibilityLabel
        self.items = items
    }

    public var body: some View {
        IconButton(Icon.more, accessibilityLabel: accessibilityLabel) { isOpen = true }
            .overCurrentContext(isPresented: $isOpen, onDismiss: {
                pendingAction?()
                pendingAction = nil
            }) {
                ZStack(alignment: .topTrailing) {
                    // Tap outside: only closes the menu (the cover swallows the touch, nothing beneath is hit).
                    Color.black.opacity(0.001).ignoresSafeArea()
                        .onTapGesture { isOpen = false }
                        .accessibilityHidden(true)
                    OverflowMenuCard(items: items, dismiss: { isOpen = false }, perform: { pendingAction = $0.action })
                        .padding(.top, ComponentSize.topAppBar - Spacing.sm)
                        .padding(.trailing, Spacing.sm)
                }
            }
    }
}

/// The menu card (also usable inline).
public struct OverflowMenuCard: View {
    private let items: [OverflowMenuItem]
    private let dismiss: () -> Void
    private let perform: (OverflowMenuItem) -> Void

    public init(items: [OverflowMenuItem], dismiss: @escaping () -> Void) {
        self.init(items: items, dismiss: dismiss, perform: { $0.action() })
    }

    init(items: [OverflowMenuItem], dismiss: @escaping () -> Void, perform: @escaping (OverflowMenuItem) -> Void) {
        self.items = items
        self.dismiss = dismiss
        self.perform = perform
    }

    public var body: some View {
        VStack(spacing: M.itemGap) {
            ForEach(items) { item in
                Button {
                    dismiss()
                    perform(item)
                } label: {
                    HStack(spacing: Spacing.md) {
                        Image(systemName: item.icon)
                            .font(.system(size: M.icon))
                            .foregroundStyle(item.isDestructive ? AppColor.error : AppColor.onSecondaryContainer)
                            .frame(width: M.iconDisc, height: M.iconDisc)
                            .background(item.isDestructive ? AppColor.dangerTile : AppColor.secondaryContainer, in: Circle())
                        Text(item.title)
                            .typeStyle(.labelLarge)
                            .foregroundStyle(item.isDestructive ? AppColor.error : AppColor.onSurface)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, M.itemPaddingH)
                    // Every item spans the whole card (tap target = full menu width, not the label): the menu width
                    // lives on the items so the fixed-size stack lays them all out at its widest width.
                    .frame(minWidth: M.minWidth - 2 * M.padding, maxWidth: .infinity, minHeight: M.itemHeight, alignment: .leading)
                    .contentShape(RoundedRectangle(cornerRadius: M.itemRadius))
                }
                .buttonStyle(MenuItemStyle())
                .opacity(item.isDisabled ? 0.38 : 1)
                if item.hasDividerBelow {
                    RowDivider().padding(.horizontal, M.itemPaddingH).padding(.vertical, M.padding - M.itemGap)
                }
            }
        }
        .padding(M.padding)
        .fixedSize()
        .background(AppColor.dialogSurface, in: RoundedRectangle(cornerRadius: M.radius))
        .overlayRim(cornerRadius: M.radius)
        .elevation(.menu, cornerRadius: M.radius)
    }
}

private struct MenuItemStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(
            configuration.isPressed ? AppColor.menuItemPressed : Color.clear,
            in: RoundedRectangle(cornerRadius: Tokens.Component.Menu.itemRadius)
        )
    }
}

#Preview("Menu") {
    OverflowMenuCard(items: [
        OverflowMenuItem(icon: Icon.settings, title: "Cài đặt chuyến đi") {},
        OverflowMenuItem(icon: Icon.history, title: "Lịch sử thay đổi") {},
        OverflowMenuItem(icon: Icon.delete, title: "Xoá", isDestructive: true) {},
    ], dismiss: {})
    .padding(18)
    .background(AppColor.scrimOverlay)
}
