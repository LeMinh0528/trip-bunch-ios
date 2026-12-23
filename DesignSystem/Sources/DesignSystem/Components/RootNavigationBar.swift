import SwiftUI

/// Navigation bar of the root screens (`component.navigationBar`, design-01): a flat 80pt bar flush with the bottom,
/// card colour running on through the system inset, 1pt outline-variant line on top, no margins / radius / shadow.
/// Selected item: 64×32 primary-container indicator with the filled icon in primary, label 13/700 primary; others:
/// outlined on-surface icon, label 13/500 on-surface-variant. The caller
/// floats it over the content (`RootNavigationBar.clearance` above the system inset) and hides it while the root list
/// scrolls down (`hideOnScroll`): root screens report their scroll through `\.rootBarScroll`, FABs follow `\.rootBarHidden`.
public struct RootNavigationBar: View {
    private typealias N = Tokens.Component.NavigationBar

    /// Space the bar takes above the system bottom inset (bar + `marginBottom`, 0): root screens inset their content by
    /// this so lists scroll under the bar and the FAB / snackbar sit `fabGapAbove` (16) above it.
    public static let clearance: CGFloat = N.height + N.marginBottom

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
    /// Label follows Dynamic Type up to 1.3× (13 → ~17, `adaptation.fontScale200.navLabelMax`); icons keep their size.
    @ScaledMetric(relativeTo: .caption) private var labelSize = N.Label.size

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
                            .background(isOn ? AppColor.primaryContainer : Color.clear, in: RoundedRectangle(cornerRadius: N.Indicator.radius))
                        // 13pt like the system tab bar, capped at 1.3× (bold = the 700 file; no bold label role).
                        Text(item.title)
                            .font((isOn ? TypeStyle.figureMedium : TypeStyle.labelMedium).font(
                                size: min(labelSize, N.Label.size * Tokens.Adaptation.FontScale200.navLabelMax)
                            ))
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
                // Long-press at accessibility text sizes shows the enlarged label (Large Content Viewer).
                .accessibilityShowsLargeContentViewer {
                    Image(systemName: isOn ? item.selectedIcon : item.icon)
                    Text(item.title)
                }
            }
        }
        .padding(.vertical, N.padding[0])
        .padding(.horizontal, N.padding[1])
        .frame(height: N.height)
        .background(AppColor.navigationBar.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { RowDivider() }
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
    .frame(maxHeight: .infinity, alignment: .bottom)
    .background(AppColor.contentTray)
}
