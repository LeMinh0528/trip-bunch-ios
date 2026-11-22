import SwiftUI

/// Scaffold of a full-height sheet (pickers, lists): header row with title + X, scrolling content,
/// optional sticky footer. Apply `.fullHeightSheet()` on the presented view (CODING_RULES §7.3).
public struct SheetScaffold<Content: View, Footer: View>: View {
    private let title: String
    private let subtitle: String?
    private let onClose: () -> Void
    private let content: Content
    private let footer: Footer

    public init(
        _ title: String, subtitle: String? = nil, onClose: @escaping () -> Void,
        @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onClose = onClose
        self.content = content()
        self.footer = footer()
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).typeStyle(.title).foregroundStyle(AppColor.onSurface)
                    if let subtitle { Text(subtitle).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
                }
                .accessibilityAddTraits(.isHeader)
                Spacer()
                TopBarIconButton(Icon.close, accessibilityLabel: tr("action_close"), action: onClose)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.md)
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.sm) { content }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.vertical, Spacing.md)
            }
            footer
        }
        .background(AppColor.background)
    }
}

extension View {
    /// Form / long-list sheet: large detent, no drag indicator, no swipe-to-dismiss (closed by X or an action).
    public func fullHeightSheet() -> some View {
        presentationDetents([.large])
            .presentationDragIndicator(.hidden)
            .interactiveDismissDisabled()
    }

    /// Short fit-content sheet: keeps handle and swipe (CODING_RULES §7.3).
    public func shortSheet() -> some View {
        presentationDetents([.medium])
            .presentationDragIndicator(.visible)
    }
}

#Preview("Sheet scaffold") {
    SheetScaffold("Chọn danh mục", onClose: {}) {
        Text("Content")
    } footer: {
        StickyFooter { PrimaryButton("Đưa vào Ngày 2") {} }
    }
}
