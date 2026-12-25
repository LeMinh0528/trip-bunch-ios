import SwiftUI

/// Top bar of the 3 root screens (Chuyến đi, Thống kê, Cài đặt) on `.rootHeaderBackground()`: title 30/36 700
/// −0.02em, the flight art (`header-flight`, `component.headerFlight`) between it and the trailing actions, then the
/// screen's own controls (period stepper, profile card) if any. Ground: sky (`rootHeaderSky`) flat for the top 40 %,
/// fading to the surface at its bottom; no bottom line. Without controls the header ends under the title row, so the
/// content starts 16 below it (the body's top gutter).
public struct BrandHeader<Trailing: View, Bottom: View>: View {
    private typealias F = Tokens.Component.HeaderFlight
    @Environment(\.dynamicTypeSize) private var typeSize
    private let title: String
    private let trailing: Trailing
    private let bottom: Bottom

    public init(
        _ title: String,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder bottom: () -> Bottom = { EmptyView() }
    ) {
        self.title = title
        self.trailing = trailing()
        self.bottom = bottom()
    }

    private var hasBottom: Bool { Bottom.self != EmptyView.self }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: 0) {
                Text(title)
                    .typeStyle(.headlineMedium)
                    .foregroundStyle(AppColor.onRootHeader)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                trailing
            }
            // wireframe `.bar.brand.root > .t`: 18 + 36 + 14. No controls (trip list): same title top, 56 row so the
            // content starts ~26 under the title text.
            .frame(minHeight: hasBottom ? 68 : 56)
            .padding(.top, hasBottom ? 0 : 6)
            .padding(.horizontal, Spacing.lg)
            // Dotted trail + plane + cloud, same place on all 3 screens, under the title and actions; decorative.
            // Hidden at accessibility sizes where the title fills the row.
            .background(alignment: .topTrailing) {
                if !typeSize.isAccessibilitySize {
                    Image("header-flight", bundle: .module)
                        .resizable()
                        .frame(width: F.width, height: F.height)
                        .padding(.top, F.top)
                        .padding(.trailing, F.end)
                        .accessibilityHidden(true)
                }
            }
            if hasBottom {
                bottom
                    .padding(.horizontal, Spacing.lg)
            }
        }
        .padding(.bottom, hasBottom ? Spacing.lg : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                stops: [.init(color: AppColor.rootHeaderSky, location: 0), .init(color: AppColor.rootHeaderSky, location: 0.4),
                        .init(color: AppColor.surface, location: 1)],
                startPoint: .top, endPoint: .bottom
            )
        )
    }
}

/// Action on the root header: 48pt square, radius 12, white 80 % with a primary 10 % ring over the sky (dark: white
/// 6 %, no ring), on-surface glyph.
public struct HeaderActionButton: View {
    private let icon: String
    private let accessibilityLabel: String
    private let action: () -> Void

    public init(_ icon: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.icon = icon
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: ComponentSize.iconSmall, weight: .regular))
                .foregroundStyle(AppColor.onSurface)
                .frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
                .background(AppColor.rootHeaderAction, in: shape)
                .overlay(shape.strokeBorder(AppColor.rootHeaderActionRing, lineWidth: 1))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

extension View {
    /// Ground of the 3 root screens and the archive: sky (`rootHeaderSky`) behind the status bar and the header;
    /// the content tray below draws the surface, without the header's 1pt line.
    public func rootHeaderBackground() -> some View {
        environment(\.isOnRootHeader, true).background(AppColor.rootHeaderSky.ignoresSafeArea())
    }
}

extension EnvironmentValues {
    var isOnRootHeader: Bool {
        get { self[OnRootHeaderKey.self] }
        set { self[OnRootHeaderKey.self] = newValue }
    }
}

private struct OnRootHeaderKey: EnvironmentKey {
    static let defaultValue = false
}

/// Icon button of the header band (48pt, on-surface-variant). Same look as `IconButton`.
public struct BandIconButton: View {
    private let icon: String
    private let accessibilityLabel: String
    private let action: () -> Void

    public init(_ icon: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.icon = icon
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View { IconButton(icon, accessibilityLabel: accessibilityLabel, action: action) }
}

/// Leading icon button of a top app bar (close, back): 48pt, on-surface, on a round glass disc (iOS 26+) like the
/// system bar's back button, so custom headers (trip detail, sheets, onboarding) match the system ones.
/// `inToolbar`: inside a navigation-bar toolbar item the system already draws the disc.
public struct TopBarIconButton: View {
    private let icon: String
    private let accessibilityLabel: String
    private let inToolbar: Bool
    private let action: () -> Void

    public init(_ icon: String, accessibilityLabel: String, inToolbar: Bool = false, action: @escaping () -> Void) {
        self.icon = icon
        self.accessibilityLabel = accessibilityLabel
        self.inToolbar = inToolbar
        self.action = action
    }

    public var body: some View {
        let button = IconButton(icon, accessibilityLabel: accessibilityLabel, isLeading: true, action: action)
        if inToolbar { button } else { button.topBarButtonDisc() }
    }
}

extension View {
    /// The round glass disc of a system bar button (44pt inside the 48pt target), iOS 26+; earlier systems draw bar
    /// buttons bare, so nothing is added there.
    @ViewBuilder public func topBarButtonDisc() -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: Circle().inset(by: (ComponentSize.iconButton - TouchTarget.minimum) / 2))
        } else {
            self
        }
    }
}

/// M3 primary tabs inside the header band (design-01): 15/500 labels, the active one 700 primary with a 3pt primary
/// indicator (top corners 3) as wide as its label; 8pt side padding so the first tab clears the edge. `badges[index]` shows a count next to a label. Accessibility text sizes (200 %):
/// a horizontal scroller of text-wide tabs (16pt padding) that keeps the selected one in view (11-adapt).
public struct PrimaryTabs: View {
    private let titles: [String]
    private let badges: [Int: Int]
    @Binding private var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var indicator

    public init(_ titles: [String], badges: [Int: Int] = [:], selection: Binding<Int>) {
        self.titles = titles
        self.badges = badges
        _selection = selection
    }

    public var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 0) { tabs(scrolls: true) }
                    }
                    .onAppear { proxy.scrollTo(selection, anchor: .center) }
                    .onChange(of: selection) { index in
                        withAnimation(Motion.standard(reduceMotion: reduceMotion)) { proxy.scrollTo(index, anchor: .center) }
                    }
                }
            } else {
                HStack(spacing: 0) { tabs(scrolls: false) }.padding(.horizontal, Spacing.sm)
            }
        }
        // Ideal height only (48pt): the label's spacers must not soak up the screen's free height.
        .fixedSize(horizontal: false, vertical: true)
        .background(AppColor.headerBand)
    }

    private func tabs(scrolls: Bool) -> some View {
        // 4 tabs (Lịch trình · Chuẩn bị · Chi phí · Thành viên): each as wide as its label at 14pt, the free width
        // shared between them, so "Thành viên" + badge fits 375pt (design-01 wireframe.css, same on Android).
        let compact = !scrolls && titles.count > 3
        return ForEach(titles.indices, id: \.self) { index in
            let isOn = index == selection
            if compact && index > 0 { Spacer(minLength: 0) }
            Button {
                withAnimation(Motion.standard(reduceMotion: reduceMotion)) { selection = index }
            } label: {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    HStack(spacing: Spacing.xs) {
                        Text(titles[index])
                            .typeFace(isOn ? .figureMedium : .titleSmall, size: compact ? 14 : TypeStyle.titleSmall.size,
                                      lineHeight: TypeStyle.titleSmall.lineHeight)
                            .lineLimit(1)
                        if let count = badges[index], count > 0 { CountBadge(count) }
                    }
                    .foregroundStyle(isOn ? AppColor.primary : AppColor.onSurfaceVariant)
                    .padding(.horizontal, Spacing.xs)
                    .background(alignment: .bottom) {
                        if isOn {
                            UnevenTopCapsule()
                                .fill(AppColor.primary)
                                .frame(height: 3)
                                .offset(y: 14)
                                .matchedGeometryEffect(id: "indicator", in: indicator)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, scrolls ? Spacing.md : compact ? 0 : Spacing.sm)
                .frame(maxWidth: scrolls || compact ? nil : .infinity, minHeight: ComponentSize.tab)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            .id(index)
        }
    }
}

/// The title as a leading toolbar item. iOS 26+ draws leading items on one shared glass capsule and proposes them
/// almost no width, which squeezed the title into the X button's capsule ("Jo…"). The title opts out of the capsule and
/// takes its ideal width, capped so a long one still ends in "…" instead of pushing the bar into its overflow menu.
private struct TopBarTitle<Subtitle: View>: ViewModifier {
    let title: String
    let subtitle: Subtitle
    @State private var screenWidth: CGFloat = 0

    /// Room left after the leading X / back button and up to two trailing icons (16 + 44 + 8 | 8 + 2×44 + 16 + slack).
    private static var reserved: CGFloat { 190 }

    func body(content: Content) -> some View {
        // Full-size frame: a pushed / presented screen is centred in the full size anyway, so it only gives the width.
        let measured = content.frame(maxWidth: .infinity, maxHeight: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { screenWidth = $0 }
        if #available(iOS 26, *) {
            measured.toolbar {
                ToolbarItem(placement: .navigationBarLeading) { label }.sharedBackgroundVisibility(.hidden)
            }
        } else {
            measured.toolbar { ToolbarItem(placement: .navigationBarLeading) { label } }
        }
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).typeStyle(.titleCard).foregroundStyle(AppColor.onSurface).lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            subtitle.typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
        }
        // Ideal width clamped to the room left: fixedSize asks the frame for its ideal, the frame caps it.
        .frame(maxWidth: max(screenWidth - Self.reserved, 120), alignment: .leading)
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// 3pt tab indicator: rounded on top only.
private struct UnevenTopCapsule: Shape {
    func path(in rect: CGRect) -> Path { TopRoundedRectangle(radius: rect.height).path(in: rect) }
}

extension View {
    /// Small top app bar of pushed sub-screens and forms on the header band (17/600 title — `platform.subTitle.ios` —,
    /// optional Body Small subtitle).
    /// The screen's content goes in `ScreenBody` / `.contentTray()` below it.
    public func topBar(_ title: String, subtitle: String? = nil) -> some View {
        topBar(title) {
            if let subtitle { Text(subtitle) }
        }
    }

    /// Same bar with a custom subtitle (Body Small, on-surface-variant), e.g. the tappable "Ngày 2 ⌄" of SCR-007.
    public func topBar<Subtitle: View>(_ title: String, @ViewBuilder subtitle: () -> Subtitle) -> some View {
        // wireframe `.bar`: iOS 17/600 title, left-aligned after the leading icon (back arrow has no text: RouterStack);
        // one line with "…" even at 200 % (11-adapt).
        environment(\.hasSystemTopBar, true)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppColor.headerBand, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .modifier(TopBarTitle(title: title, subtitle: subtitle()))
    }

    /// `topBar` on the sky ground (SCR-003a Đã lưu trữ): no bar fill and no hairline; the sky runs on behind the status
    /// bar and the bar. The screen paints its own sky-to-surface fade at the top of its content.
    public func skyTopBar(_ title: String) -> some View {
        environment(\.hasSystemTopBar, true)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .modifier(TopBarTitle(title: title, subtitle: EmptyView()))
            .rootHeaderBackground()
    }

    /// "X" close action for modal forms (no swipe-to-dismiss, CODING_RULES §7.3). Call it after `topBar`: the outer
    /// modifier's leading item comes first, so the X leads the title.
    public func closeButton(action: @escaping () -> Void) -> some View {
        toolbar {
            // Same placement as the title so the X leads it (cancellationAction would sort after leading items).
            ToolbarItem(placement: .navigationBarLeading) {
                TopBarIconButton(Icon.close, accessibilityLabel: tr("action_close"), inToolbar: true, action: action)
            }
        }
    }

    /// Root-tab / band screens draw their own header.
    public func hidesNavigationBar() -> some View { toolbar(.hidden, for: .navigationBar) }
}

#Preview("Headers") {
    VStack(spacing: 0) {
        BrandHeader("Chuyến đi", trailing: {
            BandIconButton(Icon.calendar, accessibilityLabel: "Lịch chuyến đi") {}
        }, bottom: {
            BandSegmentedControl(options: ["Tất cả", "Yêu thích", "Đã lưu trữ"], selection: .constant(0))
        })
        PrimaryTabs(["Lịch trình", "Chuẩn bị", "Chi phí", "Thành viên"], badges: [3: 2], selection: .constant(2))
        ScreenBody { Card { Text("Nội dung trong khay") } }
    }
}
