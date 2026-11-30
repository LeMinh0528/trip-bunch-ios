import SwiftUI

/// White card on the content tray (DESIGN "Cards / Containers"): surface-container-lowest, 12pt corners, 16pt
/// padding, soft teal card shadow. Inside sheets and dialogs pass `.flat` (Soft Card Rule: no shadow there).
public struct Card<Content: View>: View {
    public enum Style: Sendable {
        /// Card shadow, no border.
        case plain
        /// Suggestion card: transparent, dashed outline-variant, no shadow ("Thêm chi tiết", Wishlist entry).
        case soft
        /// Emphasised card: 1pt inner primary ring (prompts).
        case highlight
        /// Selected card: 2pt inner primary ring.
        case selected
        /// No shadow (inside a sheet, dialog or error template).
        case flat
    }

    private let style: Style
    private let padding: CGFloat
    private let content: Content

    public init(style: Style = .plain, padding: CGFloat = Spacing.lg, @ViewBuilder content: () -> Content) {
        self.style = style
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md)
        VStack(alignment: .leading, spacing: Spacing.sm) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(style == .soft ? Color.clear : AppColor.card, in: shape)
            .overlay {
                switch style {
                case .plain, .flat: EmptyView()
                case .soft: shape.strokeBorder(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                case .highlight: shape.strokeBorder(AppColor.primary, lineWidth: 1)
                case .selected: shape.strokeBorder(AppColor.primary, lineWidth: 2)
                }
            }
            .modifier(OptionalPanelShadow(enabled: style == .plain || style == .highlight || style == .selected))
    }
}

/// List group (DESIGN "list-group"): white card, 16pt side padding, clipped, rows divided by `RowDivider()`
/// (the last row has none). `isFlat` drops the shadow inside sheets.
public struct GroupedSection<Content: View>: View {
    private let isFlat: Bool
    private let isBare: Bool
    private let content: Content

    /// `isBare`: rows straight on the sheet, no white box or side padding (wireframe `.sheet .list`, pickers).
    public init(isFlat: Bool = false, isBare: Bool = false, @ViewBuilder content: () -> Content) {
        self.isFlat = isFlat || isBare
        self.isBare = isBare
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, isBare ? 0 : Spacing.lg)
            .background(isBare ? Color.clear : AppColor.card, in: RoundedRectangle(cornerRadius: Radius.md))
            .clipShape(RoundedRectangle(cornerRadius: Radius.md))
            .modifier(OptionalPanelShadow(enabled: !isFlat))
    }
}

/// 1pt outline-variant divider between rows of a `GroupedSection`.
public struct RowDivider: View {
    public init() {}
    public var body: some View { Rectangle().fill(AppColor.outlineVariant).frame(height: 1) }
}

private struct OptionalPanelShadow: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.panelShadow() } else { content }
    }
}

/// List subheader right above a group (DESIGN: Title Small, primary, sentence case), optional trailing content.
public struct SectionHeader<Trailing: View>: View {
    private let title: String
    private let trailing: Trailing

    public init(_ title: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing()
    }

    public var body: some View {
        HStack {
            Text(title).typeStyle(.titleSmall).foregroundStyle(AppColor.primary).accessibilityAddTraits(.isHeader)
            Spacer()
            trailing.typeStyle(.titleSmall).foregroundStyle(AppColor.primary)  // wireframe: right-hand `.k` too
        }
        .padding(.top, Spacing.sm)
        .padding(.horizontal, Spacing.xs)
    }
}

/// Screen body on the content tray (DESIGN "Band And Tray Rule"): a scrolling column inside the tray
/// (content-tray, 24pt top corners, upward tray shadow) laid over the header band. Gutters 16 top/sides/bottom, 8 gap;
/// `clearsFab` keeps the last row clear of a FAB (16 + 56 + 24). The system / navigation-bar inset comes from the
/// safe area, never from here (it was a fixed 96 on every screen: empty space above the bar on Thống kê, Lịch sử…).
public struct ScreenBody<Content: View>: View {
    private let content: Content
    private let clearsFab: Bool
    private let fillsViewport: Bool
    @Environment(\.rootBarScroll) private var onScroll
    @State private var viewportHeight: CGFloat = 0

    /// `fillsViewport`: the column is at least as tall as the visible tray, so a child with
    /// `.frame(maxHeight: .infinity)` (an empty state) centres in what is left; still scrolls when taller.
    public init(clearsFab: Bool = false, fillsViewport: Bool = false, @ViewBuilder content: () -> Content) {
        self.clearsFab = clearsFab
        self.fillsViewport = fillsViewport
        self.content = content()
    }

    private var bottomPadding: CGFloat { clearsFab ? Spacing.lg + ComponentSize.fab + Spacing.xl : Spacing.lg }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.sm) { content }
                    .frame(minHeight: fillsViewport ? max(0, viewportHeight - Spacing.lg - bottomPadding) : nil, alignment: .top)
                    .padding(.horizontal, Spacing.lg)
                    .padding(.top, Spacing.lg)
                    .padding(.bottom, bottomPadding)
                    .background(alignment: .bottom) { Color.clear.frame(height: 1).id(Self.endID) }
                    // iOS 16 scroll tracking: the content's frame in the scroll view's space (minY = −offset).
                    .background {
                        if onScroll != nil {
                            GeometryReader { content in
                                let frame = content.frame(in: .named(Self.endID))
                                Color.clear
                                    .onAppear { report(frame) }
                                    .onChange(of: frame) { report($0) }
                            }
                        }
                    }
            }
            .coordinateSpace(name: Self.endID)
            .background {
                GeometryReader { viewport in
                    Color.clear
                        .onAppear { viewportHeight = viewport.size.height }
                        .onChange(of: viewport.size.height) { viewportHeight = $0 }
                }
            }
            .onDisappear { onScroll?(0, 0) }
            .onAppear { Self.scrollToEndForDesignQA(proxy) }
        }
        .contentTray()
    }

    private static var endID: String { "screenBody.end" }

    private func report(_ content: CGRect) { onScroll?(-content.minY, content.height - viewportHeight) }

    /// DEBUG only: launch with `-debugScrollToEnd YES` to open scrolled to the end (bottom-inset QA screenshots);
    /// add `-debugScrollAnchor 1.5` to stop the end marker that many viewports up instead (mid-list: bar hidden).
    private static func scrollToEndForDesignQA(_ proxy: ScrollViewProxy) {
        #if DEBUG
        guard UserDefaults.standard.bool(forKey: "debugScrollToEnd") else { return }
        let anchor = UserDefaults.standard.object(forKey: "debugScrollAnchor") == nil ? 1 : UserDefaults.standard.double(forKey: "debugScrollAnchor")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { proxy.scrollTo(endID, anchor: UnitPoint(x: 0.5, y: anchor)) }
        #endif
    }
}

extension View {
    /// Puts the view in the content tray over the header band (for screens that lay out their own scroll view).
    /// Inside another tray (`.nestedInContentTray()`, e.g. SCR-028 tab bodies) it adds nothing: the outer tray shows through.
    public func contentTray() -> some View { modifier(ContentTrayModifier()) }

    /// Marks content already sitting in a content tray: nested `ScreenBody` / `.contentTray()` draw no second tray.
    public func nestedInContentTray() -> some View { environment(\.isInContentTray, true) }
}

private struct ContentTrayModifier: ViewModifier {
    @Environment(\.isInContentTray) private var isNested
    @Environment(\.isOnRootHeader) private var isOnRootHeader

    func body(content: Content) -> some View {
        if isNested {
            content // the outer tray paints the ground (and any pattern on it, e.g. trip detail)
        } else {
            content
                .background(AppColor.contentTray.ignoresSafeArea(edges: .bottom))
                // Mask (not clipShape) reaching into the bottom safe area: the tray and its list run on under the
                // floating navigation bar / home indicator instead of stopping at the safe-area line.
                .mask { TopRoundedRectangle(radius: Radius.tray).ignoresSafeArea(edges: .bottom) }
                .elevation(.tray)
                .background((isOnRootHeader ? Color.clear : AppColor.headerBand).ignoresSafeArea())
        }
    }
}

extension EnvironmentValues {
    var isInContentTray: Bool {
        get { self[InContentTrayKey.self] }
        set { self[InContentTrayKey.self] = newValue }
    }
}

private struct InContentTrayKey: EnvironmentKey {
    static let defaultValue = false
}

/// Rectangle with only the top corners rounded (content tray, bottom sheets). iOS 16 has no UnevenRoundedRectangle.
public struct TopRoundedRectangle: Shape {
    private let radius: CGFloat

    public init(radius: CGFloat) { self.radius = radius }

    public func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.width / 2, rect.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r, startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Footer holding the main action of a screen or sheet (`component.footer`): surface (sheet colour in a sheet),
/// outline-variant line on top, 12 top / 16 sides, bottom = system inset (home indicator) + 8 — nothing more is added;
/// buttons inside are the 56pt medium size. Every bottom-anchored action (forms, auth, update, join, sheets) uses it.
public struct StickyFooter<Content: View>: View {
    private let content: Content
    @Environment(\.sheetFooter) private var isInSheet

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(spacing: Spacing.sm) { content }
            .environment(\.buttonSize, .medium)
            .padding(.horizontal, Tokens.Component.Footer.paddingHorizontal)
            .padding(.top, Tokens.Component.Footer.paddingTop)
            .padding(.bottom, Spacing.sm)  // + the safe area (home indicator) below
            .background((isInSheet ? AppColor.surfaceContainerLow : AppColor.surface).ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) { RowDivider() }
    }
}

#Preview("Containers") {
    ScreenBody {
        Card { Text("Plain card") }
        Card(style: .soft) { Text("Soft card") }
        Card(style: .highlight) { Text("Highlight card") }
        Card(style: .selected) { Text("Selected card") }
        SectionHeader("Từng người") { Text("Còn lại") }
        GroupedSection {
            ListRow(title: "Ngôn ngữ", value: "Tiếng Việt", leadingIcon: Icon.language, showsChevron: true)
            RowDivider()
            ListRow(title: "Tiền tệ mặc định", value: "VND", leadingIcon: Icon.wallet, showsChevron: true)
        }
    }
}
