import SwiftUI

private typealias M = Tokens.Component.Menu

private typealias D = Tokens.Component.Dialog
import UIKit

/// TripBunch dialog (DESIGN "Hộp thoại", replaces the M3 / system alert app-wide): white, 28pt corners, 18pt from
/// the screen edges, 22/20/20 padding, deep teal shadow. A 96pt tinted wash at the top by kind, a 52pt white icon
/// tile (26pt icon) left-aligned, title 20/700 left, message 14/21 on-surface-variant, then two 48pt pills on one
/// row: secondary / Huỷ left (surface-container-high), action right (primary, or error when destructive).
public struct TripDialog {
    public enum Kind: Sendable {
        /// No icon or brand icon: secondary-container wash, primary icon.
        case brand
        /// Warning (default icon): warning-container wash, warning icon.
        case warning
        /// Error / destructive: error-container wash, error icon.
        case danger
        /// Success: brand colours, icon, title and message centred.
        case success
    }

    public struct Action {
        public let title: String
        public let icon: String?
        public let isDestructive: Bool
        public let handler: () -> Void

        public init(_ title: String, icon: String? = nil, isDestructive: Bool = false, handler: @escaping () -> Void) {
            self.title = title
            self.icon = icon
            self.isDestructive = isDestructive
            self.handler = handler
        }
    }

    public let kind: Kind
    public let icon: String?
    public let title: String
    public let message: String?
    /// Main action (right). Nil with only `cancel` → one full-width button.
    public let primary: Action?
    /// Huỷ / secondary (left).
    public let cancel: Action?
    /// false: only the two buttons close it (no scrim tap), e.g. "Tạo chuyến đi thành công!".
    public let dismissesOnScrim: Bool
    /// Header art (asset `dialog-*`, `component.dialog.art*`): full-width picture on top instead of the icon tile;
    /// wash only for warning / danger (brand = plain white); title 22/28, message 16/23, 52pt buttons.
    public let art: String?
    /// Buttons always stacked, action on top (long action label, e.g. "Xem số dư của Lan" / "Đóng").
    public let stacksActions: Bool

    public init(
        kind: Kind = .brand, icon: String? = nil, title: String, message: String? = nil, primary: Action?, cancel: Action?,
        dismissesOnScrim: Bool = true, art: String? = nil, stacksActions: Bool = false
    ) {
        self.dismissesOnScrim = dismissesOnScrim
        self.art = art
        self.stacksActions = stacksActions
        self.kind = kind
        self.icon = icon
        self.title = title
        self.message = message
        self.primary = primary
        self.cancel = cancel
    }
}

extension TripDialog {
    /// "Bỏ … đang nhập?" when closing a form with unsaved changes (SCR-004 / SCR-007 / SCR-011): "Tiếp tục nhập"
    /// left, red "Bỏ" right; the scrim counts as "Tiếp tục nhập".
    public static func discardChanges(title: String, onKeep: @escaping () -> Void, onDiscard: @escaping () -> Void) -> TripDialog {
        TripDialog(
            kind: .danger, title: title, message: tr("form_discard_body"),
            primary: Action(tr("form_discard_confirm"), isDestructive: true, handler: onDiscard),
            cancel: Action(tr("form_discard_keep"), handler: onKeep),
            art: "dialog-discard"
        )
    }
}

/// The dialog card itself (also usable inline in previews).
public struct TripDialogCard<Accessory: View>: View {
    private let dialog: TripDialog
    private let accessory: Accessory
    private let dismiss: () -> Void

    public init(_ dialog: TripDialog, dismiss: @escaping () -> Void, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.dialog = dialog
        self.dismiss = dismiss
        self.accessory = accessory()
    }

    public var body: some View {
        let isCentered = dialog.kind == .success
        VStack(alignment: isCentered ? .center : .leading, spacing: Spacing.md) {
            if let art = dialog.art {
                // Negative padding: the picture spans the whole card, its own whitespace is the top margin.
                Image(art, bundle: .module).resizable().scaledToFit()
                    .padding(.horizontal, -D.paddingH)
                    .padding(.bottom, -Spacing.xs)
                    .accessibilityHidden(true)
            } else if isCentered, dialog.icon != nil {
                // `trip-created.svg` (136×104), DESIGN "Minh hoạ".
                Illustration(.tripCreated)
            } else if let icon = dialog.icon {
                Image(systemName: icon)
                    .font(.system(size: D.icon, weight: .medium))
                    .foregroundStyle(colors.icon)
                    .frame(width: D.iconTile, height: D.iconTile)
                    .background(AppColor.raisedTile, in: RoundedRectangle(cornerRadius: D.iconTileRadius))
                    .elevation(.small, cornerRadius: D.iconTileRadius)
                    .accessibilityHidden(true)
            }
            VStack(alignment: isCentered ? .center : .leading, spacing: Spacing.sm) {
                // Success title: wireframe `.b` 17px 500 → Title Medium.
                // Without an icon tile the wireframe uses `.b` (14/500) for the title (SCR-002 transfer).
                title
                    .foregroundStyle(AppColor.onSurface)
                    .accessibilityAddTraits(.isHeader)
                if let message = dialog.message {
                    Group {
                        if dialog.art != nil {
                            Text(message).typeFace(.bodyMedium, size: D.artBodySize, lineHeight: D.artBodyLine)
                        } else {
                            Text(message).typeStyle(.bodyMedium)
                        }
                    }
                    .foregroundStyle(AppColor.onSurfaceVariant)
                }
            }
            .multilineTextAlignment(isCentered ? .center : .leading)
            accessory
            // One row (secondary left, action right); stacked, action on top, when the labels do not fit
            // (large text, English — 11-adapt.html).
            ViewThatFits(in: .horizontal) {
                if !dialog.stacksActions {
                    EqualWidthRow(spacing: D.actionGap) {
                        if let cancel = dialog.cancel { button(cancel, isMain: false) }
                        if let primary = dialog.primary { button(primary, isMain: true) }
                    }
                }
                VStack(spacing: Spacing.sm) {
                    if let primary = dialog.primary { button(primary, isMain: true) }
                    if let cancel = dialog.cancel { button(cancel, isMain: false) }
                }
            }
            .padding(.top, dialog.art == nil ? Spacing.sm : D.artActionsTop - Spacing.md)
        }
        .frame(maxWidth: .infinity, alignment: isCentered ? .center : .leading)
        .padding(.top, dialog.art == nil ? D.paddingTop : 0)
        .padding(.horizontal, D.paddingH)
        .padding(.bottom, D.paddingBottom)
        .background {
            ZStack(alignment: .top) {
                AppColor.dialogSurface
                let wash = AppColor.alpha(colors.wash, D.washAlpha, dark: D.washAlphaDark)
                LinearGradient(colors: [wash, wash.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: dialog.art == nil ? D.washHeight : D.artWashHeight)
            }
            .clipShape(RoundedRectangle(cornerRadius: D.radius))
        }
        .overlayRim(cornerRadius: D.radius)
        .elevation(.dialog, cornerRadius: D.radius)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func button(_ action: TripDialog.Action, isMain: Bool) -> some View {
        Button {
            // Handler first: it reads the ViewModel state the dismissal (a cancel intent) may clear.
            action.handler()
            dismiss()
        } label: {
            HStack(spacing: Spacing.sm) {
                if let icon = action.icon { Image(systemName: icon).font(.system(size: Tokens.Component.Dialog.buttonIcon)) }
                Group {
                    if dialog.art != nil {
                        Text(action.title).typeFace(.titleCard, size: 16, lineHeight: 20)
                    } else {
                        Text(action.title).typeStyle(.labelLarge)
                    }
                }
                .lineLimit(2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
                .frame(maxWidth: .infinity, minHeight: dialog.art == nil ? D.buttonHeight : D.artButtonHeight)
                .padding(.horizontal, Spacing.lg)
        }
        .buttonStyle(PillButtonStyle(
            background: isMain ? (action.isDestructive ? AppColor.error : AppColor.primary) : AppColor.dialogSecondary,
            foreground: isMain ? (action.isDestructive ? AppColor.onError : AppColor.onPrimary) : AppColor.onSurface
        ))
    }

    @ViewBuilder private var title: some View {
        if dialog.art != nil {
            Text(dialog.title).typeFace(.dialogTitle, size: D.artTitleSize, lineHeight: D.artTitleLine)
        } else {
            Text(dialog.title).typeStyle(dialog.kind == .success ? .titleMedium : (dialog.icon == nil ? .titleSmall : .dialogTitle))
        }
    }

    private var colors: (wash: Color, icon: Color) {
        switch dialog.kind {
        case .brand where dialog.art != nil: (.clear, AppColor.primary)  // art "plain": white, no wash
        case .brand, .success: (AppColor.secondaryContainer, AppColor.primary)
        case .warning: (AppColor.warningContainer, AppColor.warning)
        case .danger: (AppColor.errorContainer, AppColor.error)
        }
    }
}

extension View {
    /// Presents a `TripDialog` above everything (navigation and tab bars included) while `isPresented` is true.
    /// Any button runs its handler, then dismisses; tapping the scrim counts as Huỷ.
    public func tripDialog(isPresented: Binding<Bool>, _ dialog: @escaping () -> TripDialog) -> some View {
        modifier(TripDialogModifier(isPresented: isPresented, dialog: dialog, accessory: { EmptyView() }))
    }

    /// Same, with extra content between the message and the buttons (a field, a checkbox).
    public func tripDialog<Accessory: View>(
        isPresented: Binding<Bool>, _ dialog: @escaping () -> TripDialog, @ViewBuilder accessory: @escaping () -> Accessory
    ) -> some View {
        modifier(TripDialogModifier(isPresented: isPresented, dialog: dialog, accessory: accessory))
    }

    /// Item-driven variant (like `.alert(item:)`).
    public func tripDialog<Item>(item: Binding<Item?>, _ dialog: @escaping (Item) -> TripDialog) -> some View {
        let isPresented = Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
        return tripDialog(isPresented: isPresented) {
            if let value = item.wrappedValue { return dialog(value) }
            return TripDialog(title: "", primary: nil, cancel: nil)
        }
    }
}

private struct TripDialogModifier<Accessory: View>: ViewModifier {
    @Binding var isPresented: Bool
    let dialog: () -> TripDialog
    let accessory: () -> Accessory

    /// Last dialog shown: an item-driven dialog keeps its content while it fades out after the item is cleared.
    @State private var lastShown = LastShown()

    func body(content: Content) -> some View {
        content.overCurrentContext(isPresented: $isPresented) {
            let model = currentModel()
            ZStack {
                AppColor.scrimOverlay.ignoresSafeArea()
                    .onTapGesture { if model.dismissesOnScrim { dismiss(runningCancelOf: model) } }
                    .accessibilityHidden(true)
                TripDialogCard(model, dismiss: { isPresented = false }, accessory: accessory)
                    .padding(.horizontal, Tokens.Component.Dialog.margin)
            }
        }
    }

    private func currentModel() -> TripDialog {
        guard isPresented || lastShown.value == nil else { return lastShown.value ?? dialog() }
        let model = dialog()
        lastShown.value = model
        return model
    }

    private func dismiss(runningCancelOf model: TripDialog) {
        model.cancel?.handler()
        isPresented = false
    }
}

/// Buttons sharing a row equally; its ideal width is n × the widest label, so `ViewThatFits` stacks them as soon as
/// one label would wrap in its half.
private struct EqualWidthRow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let gaps = spacing * CGFloat(subviews.count - 1)
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        let widest = ideal.map(\.width).max() ?? 0
        let width = proposal.width ?? (widest * CGFloat(subviews.count) + gaps)
        let cell = (width - gaps) / CGFloat(subviews.count)
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: cell, height: nil)).height }.max() ?? 0
        guard proposal.width != nil else { return CGSize(width: width, height: height) }
        // In a ViewThatFits fit check the proposal is the available width: refuse when a label needs more.
        return CGSize(width: max(width, widest * CGFloat(subviews.count) + gaps), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cell = (bounds.width - spacing * CGFloat(subviews.count - 1)) / CGFloat(max(subviews.count, 1))
        for (index, subview) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(index) * (cell + spacing)
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: cell, height: bounds.height))
        }
    }
}

@MainActor private final class LastShown {
    var value: TripDialog?
}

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

extension View {
    /// Presents `content` over the current context (navigation and tab bars included) on a transparent background,
    /// without the cover's slide; the content fades in. Used by dialogs and the ⋯ menu.
    /// `scales: false` keeps the content in place while it fades (FAB menu, anchored to the FAB).
    /// `onDismiss` runs once the cover is gone.
    func overCurrentContext<Overlay: View>(
        isPresented: Binding<Bool>, scales: Bool = true, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Overlay
    ) -> some View {
        modifier(OverCurrentContext(isPresented: isPresented, scales: scales, onDismiss: onDismiss, overlay: content))
    }
}

private struct OverCurrentContext<Overlay: View>: ViewModifier {
    @Binding var isPresented: Bool
    let scales: Bool
    let onDismiss: (() -> Void)?
    let overlay: () -> Overlay
    @State private var isCoverShown = false
    /// Closing: the content fades out (short3) before the cover goes away without its slide.
    @State private var isClosing = false

    func body(content: Content) -> some View {
        content
            .onAppear { isCoverShown = isPresented }
            .onChange(of: isPresented) { value in
                if value {
                    isClosing = false
                    withoutAnimation { isCoverShown = true }
                } else if isCoverShown {
                    isClosing = true
                }
            }
            .fullScreenCover(isPresented: Binding(get: { isCoverShown }, set: { value in
                isCoverShown = value
                if !value { isPresented = false }
            }), onDismiss: onDismiss) {
                FadeIn(scales: scales, isClosing: isClosing, onClosed: {
                    withoutAnimation { isCoverShown = false }
                    isClosing = false
                }, content: overlay)
                .transparentPresentation()
            }
    }

    private func withoutAnimation(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }
}

/// Dialog motion (DESIGN "Chuyển động"): in = fade + scale 0.9 → 1, medium2 emphasized decelerate; out = fade short3
/// standard accelerate. Reduce Motion: fades only (short3).
private struct FadeIn<Content: View>: View {
    let scales: Bool
    let isClosing: Bool
    let onClosed: () -> Void
    let content: () -> Content
    @State private var isVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content()
            .opacity(isVisible ? 1 : 0)
            .scaleEffect(isVisible || reduceMotion || !scales ? 1 : 0.9)
            .onAppear { withAnimation(Motion.enter(reduceMotion: reduceMotion)) { isVisible = true } }
            .task(id: isClosing) {
                guard isClosing else { return }
                withAnimation(Motion.exit(reduceMotion: reduceMotion)) { isVisible = false }
                try? await Task.sleep(nanoseconds: UInt64(Motion.short3 * 1_000_000_000))
                onClosed()
            }
    }
}

extension View {
    /// Clear background of a full-screen cover (`presentationBackground` from iOS 16.4; superview fix before).
    fileprivate func transparentPresentation() -> some View {
        Group {
            if #available(iOS 16.4, *) {
                presentationBackground(.clear)
            } else {
                background(ClearPresentationBackground())
            }
        }
    }
}

/// iOS 16.0–16.3: clears the hosting views behind a full-screen cover once it is in the window.
private struct ClearPresentationBackground: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { ClearingView() }
    func updateUIView(_ uiView: UIView, context: Context) {}

    private final class ClearingView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            superview?.superview?.backgroundColor = .clear
        }
    }
}

#Preview("Dialog") {
    VStack(spacing: Spacing.lg) {
        TripDialogCard(TripDialog(
            kind: .danger, icon: Icon.logout, title: "Đăng xuất?", message: "Dữ liệu trên máy này sẽ được xoá.",
            primary: .init("Đăng xuất", isDestructive: true) {}, cancel: .init("Huỷ") {}
        ), dismiss: {})
        TripDialogCard(TripDialog(
            kind: .success, icon: Icon.checkCircle, title: "Đã tạo chuyến đi", message: "Mời bạn bè tham gia ngay.",
            primary: .init("Mời bạn bè") {}, cancel: nil
        ), dismiss: {})
        OverflowMenuCard(items: [
            OverflowMenuItem(icon: Icon.settings, title: "Cài đặt chuyến đi") {},
            OverflowMenuItem(icon: Icon.history, title: "Lịch sử thay đổi") {},
            OverflowMenuItem(icon: Icon.delete, title: "Xoá", isDestructive: true) {},
        ], dismiss: {})
    }
    .padding(18)
    .background(AppColor.scrimOverlay)
}
