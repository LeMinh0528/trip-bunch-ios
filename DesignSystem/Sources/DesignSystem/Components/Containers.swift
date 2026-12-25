import SwiftUI

/// Card on the surface (DESIGN "Thẻ", design-01): card colour, 16pt corners, 16pt padding, 1pt outline-variant inner
/// border, no shadow. Inside sheets and dialogs pass `.flat` (no border there).
public struct Card<Content: View>: View {
    public enum Style: Sendable {
        /// 1pt outline-variant border.
        case plain
        /// Suggestion card: transparent, dashed outline-variant, no shadow ("Thêm chi tiết", Wishlist entry).
        case soft
        /// Emphasised card: 1.5pt inner primary ring (prompts).
        case highlight
        /// Selected card: 2pt inner primary ring.
        case selected
        /// No border (inside a sheet, dialog or error template).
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
        let shape = RoundedRectangle(cornerRadius: Radius.card)
        VStack(alignment: .leading, spacing: Spacing.sm) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(style == .soft ? Color.clear : AppColor.card, in: shape)
            .overlay {
                switch style {
                case .flat: EmptyView()
                case .plain: shape.strokeBorder(AppColor.outlineVariant, lineWidth: 1)
                case .soft: shape.strokeBorder(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                case .highlight: shape.strokeBorder(AppColor.primary, lineWidth: 1.5)
                case .selected: shape.strokeBorder(AppColor.primary, lineWidth: 2)
                }
            }
    }
}

/// List group (DESIGN "list-group"): card colour, 16pt corners, 1pt outline-variant border, 16pt side padding, clipped,
/// rows divided by `RowDivider()` (the last row has none). `isFlat` drops the border inside sheets.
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
            .background(isBare ? Color.clear : AppColor.card, in: RoundedRectangle(cornerRadius: Radius.card))
            .clipShape(RoundedRectangle(cornerRadius: Radius.card))
            .overlay { if !isFlat { RoundedRectangle(cornerRadius: Radius.card).strokeBorder(AppColor.outlineVariant, lineWidth: 1) } }
    }
}

/// 1pt outline-variant divider between rows of a `GroupedSection`.
public struct RowDivider: View {
    public init() {}
    public var body: some View { Rectangle().fill(AppColor.outlineVariant).frame(height: 1) }
}

/// Section / group title right above a group (design-01: ink 16/22 700 −0.01em, sentence case — primary is kept for
/// actions and the balance card); optional trailing content in 12/16 500 on-surface-variant.
public struct SectionHeader<Trailing: View>: View {
    private let title: String
    private let trailing: Trailing

    public init(_ title: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing()
    }

    public var body: some View {
        HStack {
            Text(title).sectionTitleStyle().accessibilityAddTraits(.isHeader)
            Spacer()
            trailing.typeFace(.labelMedium, size: 12, lineHeight: 16).foregroundStyle(AppColor.onSurfaceVariant)
        }
        .padding(.top, Spacing.sm)
        .padding(.horizontal, Spacing.xs)
    }
}

/// Screen body on the content tray (design-01: plain surface under the flat header and its 1pt line; no rounded tray,
/// no tray shadow). Gutters 16 top/sides/bottom, 8 gap;
/// `clearsFab` keeps the last row clear of a FAB (16 + 56 + 24). The system / navigation-bar inset comes from the
/// safe area, never from here (it was a fixed 96 on every screen: empty space above the bar on Thống kê, Lịch sử…).
public struct ScreenBody<Content: View>: View {
    private let content: Content
    private let clearsFab: Bool
    private let fillsViewport: Bool
    @Environment(\.rootBarScroll) private var onScroll
    @Environment(\.collapsingHeader) private var header
    @State private var viewportHeight: CGFloat = 0
    /// Scroll offset (header mode): the top gap that keeps the content under the finger while the header shrinks.
    @State private var offset: CGFloat = 0
    /// Opening collapsed: offsets are not reported until the scroll view sits at the collapsed position.
    @State private var settling = false

    /// `fillsViewport`: the column is at least as tall as the visible tray, so a child with
    /// `.frame(maxHeight: .infinity)` (an empty state) centres in what is left; still scrolls when taller.
    public init(clearsFab: Bool = false, fillsViewport: Bool = false, @ViewBuilder content: () -> Content) {
        self.clearsFab = clearsFab
        self.fillsViewport = fillsViewport
        self.content = content()
    }

    private var bottomPadding: CGFloat { clearsFab ? Spacing.lg + ComponentSize.fab + Spacing.xl : Spacing.lg }

    /// Header mode: the header above shrinks by this much, the content gets it back as top padding (net: no jump).
    private var headerGap: CGFloat { header.map { min(max(offset, 0), $0.distance) } ?? 0 }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.sm) { content }
                    .frame(minHeight: fillsViewport ? max(0, viewportHeight - headerGap - Spacing.lg - bottomPadding) : nil, alignment: .top)
                    .padding(.horizontal, Spacing.lg)
                    .padding(.top, Spacing.lg + headerGap)
                    .padding(.bottom, bottomPadding)
                    // Header mode: tall enough to collapse the header fully, even on a short tab (blank space below).
                    // The viewport grows as the header shrinks and the top padding already holds headerGap, so
                    // viewport + distance always leaves `distance` to scroll (minus headerGap stopped at distance / 2,
                    // and HeaderSnap sent it back open).
                    .frame(minHeight: header.map { viewportHeight + $0.distance }, alignment: .top)
                    .background(alignment: .bottom) { Color.clear.frame(height: 1).id(Self.endID) }
                    .background(alignment: .top) {
                        if let header {
                            VStack(spacing: 0) {
                                Color.clear.frame(height: 0).id(Self.topID)
                                Color.clear.frame(height: header.distance)
                                Color.clear.frame(height: 1).id(Self.collapsedID)
                            }
                        }
                    }
                    // iOS 16 scroll tracking: the content's frame in the scroll view's space (minY = −offset).
                    .background {
                        if onScroll != nil || header != nil {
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
            .modifier(HeaderSnap(distance: header?.distance ?? 0))
            .background {
                GeometryReader { viewport in
                    Color.clear
                        .onAppear { viewportHeight = viewport.size.height }
                        .onChange(of: viewport.size.height) { viewportHeight = $0 }
                }
            }
            .onDisappear { onScroll?(0, 0) }
            .onAppear {
                Self.scrollToEndForDesignQA(proxy)
                // Switching tabs while collapsed: the new tab stays collapsed, starting at its top under the tabs.
                if header?.startsCollapsed == true {
                    settling = true
                    DispatchQueue.main.async {
                        proxy.scrollTo(Self.collapsedID, anchor: .top)
                        DispatchQueue.main.async { settling = false }
                    }
                }
            }
            .onChange(of: header?.scrollToTop ?? 0) { _ in
                withAnimation(.easeOut(duration: 0.3)) { proxy.scrollTo(Self.topID, anchor: .top) }
            }
        }
        .contentTray()
    }

    private static var endID: String { "screenBody.end" }
    private static var topID: String { "screenBody.top" }
    private static var collapsedID: String { "screenBody.collapsed" }

    private func report(_ content: CGRect) {
        onScroll?(-content.minY, content.height - viewportHeight)
        offset = -content.minY
        if !settling { header?.onScroll(-content.minY) }
    }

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

/// A header above a `ScreenBody` that collapses as it scrolls (SCR-028: the hero slides away, the tabs stay).
/// `ScreenBody` reports its offset, pads its top by the part already collapsed (so the content never jumps), stays tall
/// enough to collapse fully, and settles released part-way scrolls to open or collapsed (iOS 17+).
public struct CollapsingHeader {
    /// Scroll distance that fully collapses the header (the hero height).
    public var distance: CGFloat
    /// The header is collapsed now: a `ScreenBody` that appears (another tab) opens at the collapsed position.
    public var startsCollapsed: Bool
    /// Changing it scrolls back to the top (tap on the selected tab).
    public var scrollToTop: Int
    public var onScroll: (CGFloat) -> Void

    public init(distance: CGFloat, startsCollapsed: Bool, scrollToTop: Int, onScroll: @escaping (CGFloat) -> Void) {
        self.distance = distance
        self.startsCollapsed = startsCollapsed
        self.scrollToTop = scrollToTop
        self.onScroll = onScroll
    }
}

extension EnvironmentValues {
    public var collapsingHeader: CollapsingHeader? {
        get { self[CollapsingHeaderKey.self] }
        set { self[CollapsingHeaderKey.self] = newValue }
    }
}

private struct CollapsingHeaderKey: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue: CollapsingHeader? = nil
}

/// Released part-way through the collapse: end open or collapsed, whichever is nearer.
private struct HeaderSnap: ViewModifier {
    let distance: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 17, *), distance > 0 {
            content.scrollTargetBehavior(HeaderSnapBehavior(distance: distance))
        } else {
            content
        }
    }
}

@available(iOS 17, *)
private struct HeaderSnapBehavior: ScrollTargetBehavior {
    let distance: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let y = target.rect.minY
        if y > 0, y < distance { target.rect.origin.y = y < distance / 2 ? 0 : distance }
    }
}

extension View {
    /// Section / group title type (design-01 `.k`): ink 16/22 700 −0.01em.
    public func sectionTitleStyle() -> some View {
        typeFace(.figureMedium, size: 16, lineHeight: 22, tracking: -0.16).foregroundStyle(AppColor.onSurface)
    }

    /// Puts the view in the content tray over the header band (for screens that lay out their own scroll view).
    /// Inside another tray (`.nestedInContentTray()`, e.g. SCR-028 tab bodies) it adds nothing: the outer tray shows through.
    public func contentTray() -> some View { modifier(ContentTrayModifier()) }

    /// Marks content already sitting in a content tray: nested `ScreenBody` / `.contentTray()` draw no second tray.
    public func nestedInContentTray() -> some View { environment(\.isInContentTray, true) }
}

private struct ContentTrayModifier: ViewModifier {
    @Environment(\.isInContentTray) private var isNested
    @Environment(\.isOnRootHeader) private var isOnRootHeader
    @Environment(\.hasSystemTopBar) private var hasSystemTopBar

    func body(content: Content) -> some View {
        if isNested {
            content // the outer tray paints the ground (and any pattern on it, e.g. trip detail)
        } else {
            content
                .background(AppColor.contentTray.ignoresSafeArea(edges: .bottom))
                // Mask (not clipShape) reaching into the bottom safe area: the list runs on under the navigation bar /
                // home indicator instead of stopping at the safe-area line, but never up into the header.
                .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
                // The header's 1pt bottom line; under a system navigation bar its own hairline is that line.
                // The sky header (root screens, archive) fades into the surface with no line.
                .overlay(alignment: .top) { if !hasSystemTopBar && !isOnRootHeader { RowDivider() } }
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

extension EnvironmentValues {
    /// Set by `topBar`: the system navigation bar above draws the header's bottom hairline itself.
    var hasSystemTopBar: Bool {
        get { self[SystemTopBarKey.self] }
        set { self[SystemTopBarKey.self] = newValue }
    }
}

private struct SystemTopBarKey: EnvironmentKey {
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
