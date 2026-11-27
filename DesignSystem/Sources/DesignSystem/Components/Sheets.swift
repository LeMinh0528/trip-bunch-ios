import SwiftUI

/// Full-screen sheet (pickers, lists, forms in a sheet): sheet head with the 48pt close button, Title Sheet one line,
/// optional trailing total (16/700), an outline-variant line, scrolling content, optional footer.
/// Background surface-container-low. Apply `.fullHeightSheet()` on the presented view (CODING_RULES §7.3).
public struct SheetScaffold<Content: View, Footer: View, Trailing: View, Pinned: View>: View {
    private let title: String
    private let subtitle: String?
    private let onClose: () -> Void
    private let trailing: Trailing
    private let content: Content
    private let footer: Footer
    private let pinned: Pinned

    /// `pinned`: content between the head and the scroll view that stays put (range summary + weekday row).
    public init(
        _ title: String, subtitle: String? = nil, onClose: @escaping () -> Void,
        @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }, @ViewBuilder pinned: () -> Pinned = { EmptyView() }
    ) {
        self.pinned = pinned()
        self.title = title
        self.subtitle = subtitle
        self.onClose = onClose
        self.trailing = trailing()
        self.content = content()
        self.footer = footer()
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.xs) {
                TopBarIconButton(Icon.close, accessibilityLabel: tr("action_close"), action: onClose)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).typeStyle(.titleSheet).foregroundStyle(AppColor.onSurface).lineLimit(1)
                    if let subtitle { Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                trailing.typeStyle(.figureMedium).foregroundStyle(AppColor.onSurface)
            }
            .padding(.leading, Spacing.sm)
            .padding(.trailing, Spacing.lg)
            // `sheet.fullSheetTop`: no handle on a full-screen sheet, 16pt above the head.
            .padding(.top, Tokens.Component.Sheet.fullSheetTop)
            .padding(.bottom, Spacing.sm)
            RowDivider()
            pinned
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.sm) { content }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.vertical, Spacing.lg)
            }
            footer.environment(\.sheetFooter, true)
        }
        .background(AppColor.surfaceContainerLow.ignoresSafeArea())
    }
}

extension EnvironmentValues {
    /// True inside a sheet footer: `StickyFooter` takes the sheet colour (DESIGN "sheet-footer").
    var sheetFooter: Bool {
        get { self[SheetFooterKey.self] }
        set { self[SheetFooterKey.self] = newValue }
    }
}

private struct SheetFooterKey: EnvironmentKey {
    static let defaultValue = false
}

/// Title + full-width secondary sentence at the top of a short sheet (DESIGN "Tiêu đề bảng trượt": 18/26 600).
public struct SheetTitle: View {
    private let title: String
    private let message: String?

    public init(_ title: String, message: String? = nil) {
        self.title = title
        self.message = message
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title).typeStyle(.titleSheet).foregroundStyle(AppColor.onSurface).accessibilityAddTraits(.isHeader)
            if let message { Text(message).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// Form / long-list sheet: large detent, no drag indicator, no swipe-to-dismiss (closed by X or an action).
    public func fullHeightSheet() -> some View {
        presentationDetents([.large])
            .presentationDragIndicator(.hidden)
            .interactiveDismissDisabled()
    }

    /// Short fit-content sheet: keeps handle and swipe (CODING_RULES §7.3); M3 bottom sheet colour.
    /// No bottom padding of its own: the safe area already holds the home indicator, and a footer adds its 8
    /// (`sheet.paddingBottom` 28 is the wireframe's gesture area, it was added on top of the inset).
    public func shortSheet() -> some View {
        // Content from the top (under the handle), the sheet colour filling the whole detent — it used to sit
        // centred on a white sheet.
        padding(.top, Spacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AppColor.surfaceContainerLow.ignoresSafeArea())
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
    }
}

#Preview("Sheet scaffold") {
    SheetScaffold("Khoản dự kiến", onClose: {}) {
        GroupedSection(isFlat: true) { ListRow(title: "Vé cáp treo", value: "1.200.000đ") }
    } footer: {
        StickyFooter { PrimaryButton("Đưa vào Ngày 2") {} }
    } trailing: {
        Text("6.400.000đ")
    }
}
