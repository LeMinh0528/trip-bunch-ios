import SwiftUI

private typealias D = Tokens.Component.Dialog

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

    public init(
        kind: Kind = .brand, icon: String? = nil, title: String, message: String? = nil, primary: Action?, cancel: Action?,
        dismissesOnScrim: Bool = true, art: String? = nil
    ) {
        self.dismissesOnScrim = dismissesOnScrim
        // Delete confirmations (danger + trash icon) get the trash-can header art instead of the small icon tile
        // (2026-12-23: the tile read cheap next to the art dialogs); same look as "Bỏ … đang nhập?".
        // "Kết thúc hành trình?" (flag icon, every entry point) gets the finish-flag header (2026-12-24).
        self.art = art ?? (kind == .danger && icon == Icon.delete ? "dialog-discard" : icon == Icon.flag ? "dialog-end" : nil)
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
                EqualWidthRow(spacing: D.actionGap) {
                    if let cancel = dialog.cancel { button(cancel, isMain: false) }
                    if let primary = dialog.primary { button(primary, isMain: true) }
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
        // Scrim as the cover's backdrop: shown at once, no fade / scale (2026-12-24); only the card animates.
        content.overCurrentContext(isPresented: $isPresented, backdrop: {
            AppColor.scrimOverlay.ignoresSafeArea()
                .onTapGesture {
                    let model = currentModel()
                    if model.dismissesOnScrim { dismiss(runningCancelOf: model) }
                }
                .accessibilityHidden(true)
        }) {
            TripDialogCard(currentModel(), dismiss: { isPresented = false }, accessory: accessory)
                .padding(.horizontal, Tokens.Component.Dialog.margin)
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
    }
    .padding(18)
    .background(AppColor.scrimOverlay)
}
