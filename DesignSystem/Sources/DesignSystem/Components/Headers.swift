import SwiftUI

/// Top bar of the 3 root screens (Chuyến đi, Thống kê, Cài đặt) on `.rootHeaderBackground()`: title 34/40 bold with
/// the landscape art behind it on the right, trailing actions, then the screen's own controls (segment, period
/// stepper, profile card). Art (`assets.rootHeader`, dark appearance in the asset): 50 % of the width (max 225), 26pt
/// from the right edge, its bottom on the top of the controls, spilling up into the status bar. Content starts in the tray below.
public struct BrandHeader<Trailing: View, Bottom: View>: View {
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

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: 0) {
                Text(title)
                    .typeFace(.displaySmall, size: 34, lineHeight: 40, tracking: -0.68)
                    .foregroundStyle(AppColor.onRootHeader)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                trailing
            }
            .frame(minHeight: 84)
            .padding(.horizontal, Spacing.lg)
            .background { art }
            bottom
                .padding(.horizontal, Spacing.lg)
        }
        .padding(.bottom, Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var art: some View {
        GeometryReader { row in
            let width = min(row.size.width * 0.5, 225)
            let height = width * 279 / 545
            Image("HeaderLandscape", bundle: .module)
                .resizable()
                .frame(width: width, height: height)
                .position(x: row.size.width - 26 - width / 2, y: row.size.height + Spacing.md - height / 2)
        }
        .accessibilityHidden(true)
    }
}

/// Trip detail band art (`header-mist`, 228×95): misty ridges + sun at the bottom-right, behind the actions and hero.
public struct BandMistArt: View {
    @Environment(\.colorScheme) private var scheme
    public init() {}
    public var body: some View {
        Image("HeaderMist", bundle: .module).resizable().frame(width: 228, height: 95)
            .opacity(scheme == .dark ? 0.45 : 1).accessibilityHidden(true)
    }
}

/// Trip detail tray pattern (`tray-topo`, 340×300): contour lines, primary-tinted (both themes).
public struct TrayTopoPattern: View {
    public init() {}
    public var body: some View {
        Image("tray-topo", bundle: .module).renderingMode(.template).resizable()
            .foregroundStyle(AppColor.primary).frame(width: 340, height: 300).accessibilityHidden(true)
    }
}

/// Action on the root header: 48pt frosted square (white 42 % + 1pt white 60 %; dark 8 % / 10 %), radius 14.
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
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: ComponentSize.iconSmall, weight: .regular))
                .foregroundStyle(AppColor.onRootHeader)
                .frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
                .background(shape.fill(AppColor.dynamic(0xFFFFFF, 0xFFFFFF, lightAlpha: 0.42, darkAlpha: 0.08)))
                .overlay(shape.strokeBorder(AppColor.dynamic(0xFFFFFF, 0xFFFFFF, lightAlpha: 0.6, darkAlpha: 0.1), lineWidth: 1))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

extension View {
    /// Ground of the 3 root screens (`color.rootHeader`) behind the status bar, `BrandHeader` and the corners of the
    /// content tray, which then draws no band colour of its own.
    public func rootHeaderBackground() -> some View {
        environment(\.isOnRootHeader, true).background(RootHeaderGradient().ignoresSafeArea())
    }
}

/// Base + a warm glow at the top-right corner (190 × 150) and a cool one on the left edge 110pt down (150 × 230).
private struct RootHeaderGradient: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(AppColor.rootHeaderBase))
            glow(context, AppColor.rootHeaderGlowWarm, center: CGPoint(x: size.width, y: 0), rx: 190, ry: 150)
            glow(context, AppColor.rootHeaderGlowCool, center: CGPoint(x: 0, y: 110), rx: 150, ry: 230)
        }
    }

    private func glow(_ context: GraphicsContext, _ color: Color, center: CGPoint, rx: CGFloat, ry: CGFloat) {
        var context = context
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: 1, y: ry / rx)
        context.fill(
            Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)),
            with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: .zero, startRadius: 0, endRadius: rx)
        )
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

/// Leading icon button of a top app bar (close, back): 48pt, on-surface.
public struct TopBarIconButton: View {
    private let icon: String
    private let accessibilityLabel: String
    private let action: () -> Void

    public init(_ icon: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.icon = icon
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View { IconButton(icon, accessibilityLabel: accessibilityLabel, isLeading: true, action: action) }
}

/// M3 primary tabs inside the header band: Title Small labels, the active one primary with a 3pt indicator as wide
/// as its label; no underline. `badges[index]` shows a count next to a label.
public struct PrimaryTabs: View {
    private let titles: [String]
    private let badges: [Int: Int]
    @Binding private var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var indicator

    public init(_ titles: [String], badges: [Int: Int] = [:], selection: Binding<Int>) {
        self.titles = titles
        self.badges = badges
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { index in
                let isOn = index == selection
                Button {
                    withAnimation(Motion.standard(reduceMotion: reduceMotion)) { selection = index }
                } label: {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        HStack(spacing: Spacing.xs) {
                            Text(titles[index]).typeStyle(.titleSmall).lineLimit(1)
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
                    .frame(maxWidth: .infinity, minHeight: ComponentSize.tab)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        // Ideal height only (48pt): the label's spacers must not soak up the screen's free height.
        .fixedSize(horizontal: false, vertical: true)
        .background(AppColor.headerBand)
    }
}

/// 3pt tab indicator: rounded on top only.
private struct UnevenTopCapsule: Shape {
    func path(in rect: CGRect) -> Path { TopRoundedRectangle(radius: rect.height).path(in: rect) }
}

extension View {
    /// Small top app bar of pushed sub-screens and forms on the header band (Title Large, optional Body Small subtitle).
    /// The screen's content goes in `ScreenBody` / `.contentTray()` below it.
    public func topBar(_ title: String, subtitle: String? = nil) -> some View {
        topBar(title) {
            if let subtitle { Text(subtitle) }
        }
    }

    /// Same bar with a custom subtitle (Body Small, on-surface-variant), e.g. the tappable "Ngày 2 ⌄" of SCR-007.
    public func topBar<Subtitle: View>(_ title: String, @ViewBuilder subtitle: () -> Subtitle) -> some View {
        // wireframe `.bar`: Title Large left-aligned after the leading icon (back arrow has no text: RouterStack).
        let subtitle = subtitle()
        return navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppColor.headerBand, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).typeStyle(.titleLarge).foregroundStyle(AppColor.onSurface).lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                        subtitle.typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                    }
                }
            }
    }

    /// "X" close action for modal forms (no swipe-to-dismiss, CODING_RULES §7.3). Call it after `topBar`: the outer
    /// modifier's leading item comes first, so the X leads the title.
    public func closeButton(action: @escaping () -> Void) -> some View {
        toolbar {
            // Same placement as the title so the X leads it (cancellationAction would sort after leading items).
            ToolbarItem(placement: .navigationBarLeading) {
                TopBarIconButton(Icon.close, accessibilityLabel: tr("action_close"), action: action)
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
        PrimaryTabs(["Lịch trình", "Chi phí", "Thành viên"], badges: [2: 2], selection: .constant(1))
        ScreenBody { Card { Text("Nội dung trong khay") } }
    }
}
