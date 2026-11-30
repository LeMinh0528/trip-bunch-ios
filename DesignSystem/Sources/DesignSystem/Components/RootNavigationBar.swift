import SwiftUI

/// Navigation bar of the root screens (`component.navigationBar`): a floating 76pt pill 12pt from the sides, warm cream
/// (dark: surface-container-high), soft shadow. Selected item: 64×32 secondary-container indicator with the filled icon
/// in primary, label 13/700 primary; others: outlined on-surface icon, label 13/500 on-surface-variant. The caller
/// floats it over the content (`RootNavigationBar.clearance` above the system inset) and hides it while the root list
/// scrolls down (`hideOnScroll`): root screens report their scroll through `\.rootBarScroll`, FABs follow `\.rootBarHidden`.
public struct RootNavigationBar: View {
    private typealias N = Tokens.Component.NavigationBar

    /// Space the bar takes above the system bottom inset (bar + 8pt gap): root screens inset their content by this so
    /// lists scroll under the bar and the FAB / snackbar sit above it.
    public static let clearance: CGFloat = N.height + Spacing.sm

    public struct Item: Identifiable, Sendable {
        public let id: Int
        public let title: String
        public let icon: String
        public let selectedIcon: String

        public init(id: Int, title: String, icon: String, selectedIcon: String) {
            self.id = id
            self.title = title
            self.icon = icon
            self.selectedIcon = selectedIcon
        }
    }

    private let items: [Item]
    @Binding private var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(items: [Item], selection: Binding<Int>) {
        self.items = items
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let isOn = item.id == selection
                Button {
                    withAnimation(Motion.standard(reduceMotion: reduceMotion)) { selection = item.id }
                } label: {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: isOn ? item.selectedIcon : item.icon)
                            .font(.system(size: ComponentSize.icon - 2))
                            .foregroundStyle(isOn ? AppColor.primary : AppColor.onSurface)
                            .frame(width: N.Indicator.width, height: N.Indicator.height)
                            .background(isOn ? AppColor.secondaryContainer : Color.clear, in: RoundedRectangle(cornerRadius: N.Indicator.radius))
                        // Fixed 13pt like the system tab bar (bold = the 700 file; `TypeStyle` has no bold label role).
                        Text(item.title)
                            .font((isOn ? TypeStyle.figureMedium : TypeStyle.labelMedium).font(size: N.Label.size))
                            .tracking(0.2)
                            .foregroundStyle(isOn ? AppColor.primary : AppColor.onSurfaceVariant)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.top, 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.vertical, N.padding[0])
        .padding(.horizontal, N.padding[1])
        .frame(height: N.height)
        .background(AppColor.navigationBar, in: RoundedRectangle(cornerRadius: N.radius))
        .overlayRim(cornerRadius: N.radius)
        // `0 2px 4px rgba(0,40,44,.06), 0 10px 28px rgba(0,40,44,.12)` (SwiftUI radius ≈ blur / 2).
        .shadow(color: AppColor.navigationBarShadow.opacity(0.06), radius: 2, x: 0, y: 2)
        .shadow(color: AppColor.navigationBarShadow.opacity(0.12), radius: 14, x: 0, y: 10)
    }
}

extension EnvironmentValues {
    /// Set on root screens: `ScreenBody` reports (offset, max offset) of its scroll view so the navigation bar can hide.
    public var rootBarScroll: ((CGFloat, CGFloat) -> Void)? {
        get { self[RootBarScrollKey.self] }
        set { self[RootBarScrollKey.self] = newValue }
    }

    /// True while the root navigation bar is scrolled away: the FAB drops from bar top + 16 to system inset + 16.
    public var rootBarHidden: Bool {
        get { self[RootBarHiddenKey.self] }
        set { self[RootBarHiddenKey.self] = newValue }
    }
}

private struct RootBarScrollKey: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue: ((CGFloat, CGFloat) -> Void)? = nil  // always nil
}

private struct RootBarHiddenKey: EnvironmentKey {
    static let defaultValue = false
}

#Preview("Navigation bar") {
    RootNavigationBar(items: [
        .init(id: 0, title: "Chuyến đi", icon: Icon.home, selectedIcon: Icon.homeFilled),
        .init(id: 1, title: "Thống kê", icon: Icon.stats, selectedIcon: Icon.statsFilled),
        .init(id: 2, title: "Cài đặt", icon: Icon.settings, selectedIcon: Icon.settingsFilled),
    ], selection: .constant(0))
    .padding()
    .background(AppColor.contentTray)
}
