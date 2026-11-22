import SwiftUI

/// White 16pt panel on the teal-grey ground (DESIGN "Cards").
public struct Card<Content: View>: View {
    public enum Style: Sendable {
        /// Panel shadow.
        case plain
        /// Dashed hairline, no shadow ("Thêm chi tiết", Wishlist entry).
        case soft
        /// 1.5pt teal ring (balance card, prompts, selected cards).
        case highlight
    }

    private let style: Style
    private let padding: CGFloat
    private let content: Content

    public init(style: Style = .plain, padding: CGFloat = 14, @ViewBuilder content: () -> Content) {
        self.style = style
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg)
        VStack(alignment: .leading, spacing: Spacing.sm) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(style == .soft ? Color.clear : AppColor.surface, in: shape)
            .overlay {
                switch style {
                case .plain: EmptyView()
                case .soft: shape.stroke(AppColor.outline, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                case .highlight: shape.stroke(AppColor.primary.opacity(0.35), lineWidth: 1.5)
                }
            }
            .modifier(OptionalPanelShadow(enabled: style != .soft))
    }
}

/// White panel of ≥ 48pt rows (DESIGN "Grouped list"). Put `RowDivider()` between rows; the last row has none.
public struct GroupedSection<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, 14)
            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.lg))
            .panelShadow()
    }
}

/// Hairline between rows of a `GroupedSection`.
public struct RowDivider: View {
    public init() {}
    public var body: some View { Rectangle().fill(AppColor.outline).frame(height: 1) }
}

private struct OptionalPanelShadow: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.panelShadow() } else { content }
    }
}

/// Short sentence-case muted label above a panel ("Từng người", "Cách chia"), with optional trailing content.
public struct SectionHeader<Trailing: View>: View {
    private let title: String
    private let trailing: Trailing

    public init(_ title: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing()
    }

    public var body: some View {
        HStack {
            Text(title).typeStyle(.label).foregroundStyle(AppColor.onSurfaceMuted).accessibilityAddTraits(.isHeader)
            Spacer()
            trailing
        }
        .padding(.top, Spacing.sm)
    }
}

/// Screen body: scrolling column on the ground colour with the standard gutters (12 top, 16 sides, 8 gap).
public struct ScreenBody<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.sm) { content }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.md)
                .padding(.bottom, 96)
        }
        .background(AppColor.background)
    }
}

/// Sticky white footer holding the primary action of a form (DESIGN "foot").
public struct StickyFooter<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(spacing: Spacing.sm) { content }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .background(AppColor.surface.ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) { Divider().overlay(AppColor.outline) }
    }
}

#Preview("Containers") {
    ScreenBody {
        Card { Text("Plain card") }
        Card(style: .soft) { Text("Soft card") }
        Card(style: .highlight) { Text("Highlight card") }
        SectionHeader("Từng người") { Text("Còn lại").typeStyle(.label).foregroundStyle(AppColor.onSurfaceMuted) }
        GroupedSection {
            ListRow(title: "Ngôn ngữ", value: "Tiếng Việt", leadingIcon: Icon.language, showsChevron: true)
            RowDivider()
            ListRow(title: "Tiền tệ mặc định", value: "VND", leadingIcon: Icon.wallet, showsChevron: true)
        }
    }
}
