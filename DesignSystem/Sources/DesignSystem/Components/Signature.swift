import SwiftUI

private typealias P = Tokens.Component.ProfileCard

/// One half of the ticket stub: a figure and its label.
public struct TicketStub: Sendable {
    public let value: String
    public let label: String

    public init(value: String, label: String) {
        self.value = value
        self.label = label
    }
}

/// "Chuyến đã đi" boarding-pass ticket (DESIGN signature, SCR-026): 20pt corners, 118° wash
/// (primary-container × secondary-container → secondary-container → success-container 38 %), card shadow.
/// Main part: 48pt primary circle with a plane, the 36/40 700 count, a one-line label, optional trailing accessory
/// (favourite mark). Stub: two halves (22/700 figure + 13pt text) split by a faint rule, under a dashed perforation
/// with two 22pt notches in the tray colour.
public struct TripTicket<Accessory: View>: View {
    private let count: String
    private let label: String
    private let stubs: (TicketStub, TicketStub)
    private let accessory: Accessory

    public init(count: String, label: String, stubs: (TicketStub, TicketStub), @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.count = count
        self.label = label
        self.stubs = stubs
        self.accessory = accessory()
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Tokens.Component.Ticket.mainGap) {
                Image(systemName: Icon.plane)
                    .font(.system(size: Tokens.Component.Ticket.discIcon, weight: .medium))
                    .foregroundStyle(AppColor.onPrimary)
                    .frame(width: Tokens.Component.Ticket.disc, height: Tokens.Component.Ticket.disc)
                    .background(AppColor.primary, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(count).typeStyle(.displaySmall).foregroundStyle(AppColor.onSurface).lineLimit(1)
                    Text(label).typeStyle(.bodyMedium).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.lg)
            .padding(.bottom, Tokens.Component.Ticket.mainBottom)
            .overlay(alignment: .topTrailing) { accessory.padding(Spacing.lg) }
            Perforation()
            HStack(spacing: 0) {
                stub(stubs.0)
                Rectangle().fill(AppColor.onSecondaryContainer.opacity(Tokens.Component.Ticket.dividerAlpha)).frame(width: 1)
                    .padding(.trailing, Tokens.Component.Ticket.stubGap)
                stub(stubs.1)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.md)
            .padding(.bottom, Tokens.Component.Ticket.stubBottom)
        }
        .foregroundStyle(AppColor.onSecondaryContainer)
        .background {
            LinearGradient(stops: [
                .init(color: AppColor.primaryContainer.opacity(Tokens.Component.Ticket.startMix), location: 0),
                .init(color: AppColor.secondaryContainer, location: Tokens.Component.Ticket.mid),
                .init(color: AppColor.successContainer.opacity(Tokens.Component.Ticket.endMix), location: 1),
            ], startPoint: UnitPoint(x: 0, y: 0.2), endPoint: UnitPoint(x: 1, y: 0.8))
            .background(AppColor.secondaryContainer)
        }
        // Dark: a white 6 % highlight on the top edge (DESIGN "Giao diện tối").
        .overlay(alignment: .top) {
            Rectangle().fill(AppColor.dynamic(0xFFFFFF, 0xFFFFFF, lightAlpha: 0, darkAlpha: 0.06)).frame(height: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Component.Ticket.radius))
        .panelShadow(cornerRadius: Tokens.Component.Ticket.radius)
        .accessibilityElement(children: .combine)
    }

    private func stub(_ stub: TicketStub) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(stub.value).font(TypeStyle.figureLarge.font(size: 22)).monospacedDigit().foregroundStyle(AppColor.onSurface)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(stub.label).font(TypeStyle.bodyMedium.font(size: Tokens.Component.Ticket.statLabel + 1)).lineLimit(1)  // tokens 0.5.1: text ≤16 +1
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Dashed 2pt line (10pt rhythm) with a 22pt notch in the tray colour at each edge.
private struct Perforation: View {
    var body: some View {
        ZStack {
            Line().stroke(AppColor.onSecondaryContainer.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
                .frame(height: 2)
            HStack {
                Circle().fill(AppColor.contentTray).frame(width: 22, height: 22).offset(x: -11)
                Spacer()
                Circle().fill(AppColor.contentTray).frame(width: 22, height: 22).offset(x: 11)
            }
        }
        .frame(height: 22)
        .padding(.vertical, -10)
        .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// "Mời bạn bè" at the top of the Members card (DESIGN): 64pt, 18pt corners, primary, card shadow; 44pt icon tile
/// (white 16 %, 14pt corners), 15/600 title + on-primary 78 % subtitle, trailing 22pt arrow.
public struct InviteFriendsButton: View {
    private let title: String
    private let subtitle: String
    private let action: () -> Void

    public init(title: String, subtitle: String, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                Image(systemName: Icon.userAdd)
                    .font(.system(size: ComponentSize.icon))
                    .frame(width: 44, height: 44)
                    .background(AppColor.onPrimary.opacity(Tokens.Component.Invite.tileAlpha), in: RoundedRectangle(cornerRadius: Tokens.Component.Invite.tileRadius))
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(TypeStyle.titleCard.font(size: Tokens.Component.Invite.titleSize + 1))
                    Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onPrimaryMuted).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: Icon.chevronRight).font(.system(size: 17, weight: .medium))
            }
            .foregroundStyle(AppColor.onPrimary)
            .padding(.vertical, 10)
            .padding(.leading, 10)
            .padding(.trailing, Spacing.md)
            .frame(minHeight: 64)
            .background(AppColor.primary, in: RoundedRectangle(cornerRadius: Radius.invite))
            .panelShadow(cornerRadius: Radius.invite)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// One day chip (DESIGN "Chip ngày"): 36pt pill, surface-container-high, 13pt on-surface-variant with the day part
/// 600; selected primary / on-primary.
public struct DayChip: View {
    private let day: String
    private let detail: String?
    private let isSelected: Bool
    private let action: () -> Void

    public init(day: String, detail: String? = nil, isSelected: Bool, action: @escaping () -> Void) {
        self.day = day
        self.detail = detail
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(day).font(TypeStyle.titleCard.font(size: Tokens.Component.DayChip.textSize + 1))
                    .foregroundStyle(isSelected ? AppColor.onPrimary : AppColor.onSurface)
                if let detail {
                    Text(detail).font(TypeStyle.bodyMedium.font(size: Tokens.Component.DayChip.textSize + 1))
                        .foregroundStyle(isSelected ? AppColor.onPrimaryMuted : AppColor.onSurfaceVariant)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(isSelected ? AppColor.primary : AppColor.surfaceContainerHigh, in: Capsule())
            .frame(minHeight: TouchTarget.minimum)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// Horizontally scrolling row of `DayChip`s that bleeds to the right edge and fades out over 40pt.
public struct DayChipRow<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) { content }
                .padding(.trailing, 40)
        }
        .mask {
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 40)
            }
        }
        .padding(.trailing, -Spacing.lg)
    }
}

/// Collapsible day block (DESIGN "Khối theo ngày"): white, 16pt corners, card shadow (none in a sheet). The header
/// (14/16 padding) has "Ngày n" 18/24 700 with a 22pt primary chevron that turns 180° when open, a one-line
/// 12/16 meta under it and the 16/24 700 total on the right. Open: header on secondary-container, rows below
/// (16pt side padding).
public struct DayBlock<Content: View>: View {
    private let title: String
    private let meta: String
    private let total: String?
    private let isInSheet: Bool
    @Binding private var isOpen: Bool
    private let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        title: String, meta: String, total: String?, isOpen: Binding<Bool>, isInSheet: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.meta = meta
        self.total = total
        _isOpen = isOpen
        self.isInSheet = isInSheet
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) {
            Button {
                // Height medium2 standard; items fade in short3 (DESIGN "Gập / mở khối ngày"). Reduce Motion: instant.
                withAnimation(Motion.standard(reduceMotion: reduceMotion, duration: Motion.medium2)) { isOpen.toggle() }
            } label: {
                HStack(alignment: .top, spacing: Spacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(title).font(TypeStyle.figureMedium.font(size: 18)).foregroundStyle(AppColor.onSurface)
                            Image(systemName: Icon.expand)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppColor.primary)
                                .frame(width: Tokens.Component.DayBlock.chevron, height: Tokens.Component.DayBlock.chevron)
                                .rotationEffect(.degrees(isOpen ? 180 : 0))
                                .animation(Motion.standard(reduceMotion: reduceMotion, duration: Motion.medium1), value: isOpen)
                        }
                        Text(meta).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let total { MoneyText(total, style: .figureMedium) }
                }
                .padding(.vertical, Tokens.Component.DayBlock.headerPadding[0])
                .padding(.horizontal, Tokens.Component.DayBlock.headerPadding[1])
                .background(isOpen ? AppColor.secondaryContainer : AppColor.card)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(Text(isOpen ? tr("ext_budget_day_expanded") : tr("ext_budget_day_collapsed")))
            if isOpen {
                VStack(spacing: 0) { content }
                    .padding(.horizontal, Tokens.Component.DayBlock.listPaddingH)
                    .transition(.opacity.animation(reduceMotion ? nil : .linear(duration: Motion.short3).delay(Tokens.Motion.Stagger.dayBlockItems)))
            }
        }
        .background(AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
        .modifier(DayBlockShadow(enabled: !isInSheet))
    }
}

private struct DayBlockShadow: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View { if enabled { content.panelShadow(cornerRadius: Radius.lg) } else { content } }
}

/// Settings profile card in the header band (DESIGN signature): primary, 20pt corners, 16pt padding, on-primary
/// text; dashed route + pin motif bottom-right at 16–18 %; 52pt avatar (on-primary / primary) with a 3pt white
/// 28 % ring; name Title Large, secondary line on-primary 78 %. `trailing`: e.g. an edit button.
public struct ProfileCard<Trailing: View>: View {
    private let name: String
    private let initials: String
    private let subtitle: String?
    private let trailing: Trailing

    public init(name: String, initials: String, subtitle: String?, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.name = name
        self.initials = initials
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: Spacing.lg) {
            Text(initials)
                .font(TypeStyle.titleLarge.font(size: 20))
                .foregroundStyle(AppColor.profileCard)
                .frame(width: P.avatar, height: P.avatar)
                .background(AppColor.onProfileCard, in: Circle())
                .padding(P.avatarRing)
                .background(AppColor.alpha(AppColor.onProfileCard, P.ringAlpha, dark: 0.22), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).typeStyle(.titleLarge).lineLimit(1)
                if let subtitle { Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onProfileCard.opacity(P.mutedMix)).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .foregroundStyle(AppColor.onProfileCard)
        .padding(Spacing.lg)
        .background {
            ZStack(alignment: .bottomTrailing) {
                AppColor.profileCard
                RouteMotif().stroke(AppColor.onProfileCard.opacity(P.routeAlpha), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 6]))
                    .frame(width: 140, height: 70)
                Image(systemName: Icon.pin).font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppColor.onProfileCard.opacity(P.pinAlpha))
                    .padding(.trailing, 18).padding(.bottom, 44)
            }
            .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: P.radius))
        .accessibilityElement(children: .combine)
    }

    private struct RouteMotif: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addCurve(to: CGPoint(x: rect.maxX - 26, y: rect.minY + 26),
                          control1: CGPoint(x: rect.midX - 10, y: rect.maxY - 6),
                          control2: CGPoint(x: rect.midX, y: rect.minY + 10))
            return path
        }
    }
}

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

#Preview("Signature") {
    ScrollView {
        VStack(spacing: Spacing.lg) {
            TripTicket(count: "12", label: "chuyến đã đi", stubs: (.init(value: "38", label: "ngày"), .init(value: "9", label: "tỉnh thành"))) {
                Image(systemName: Icon.heart)
            }
            InviteFriendsButton(title: "Mời bạn bè", subtitle: "Gửi link hoặc mã QR để vào chuyến đi") {}
            DayChipRow {
                DayChip(day: "Ngày 1", detail: "T6 12/12", isSelected: true) {}
                DayChip(day: "Ngày 2", detail: "T7 13/12", isSelected: false) {}
                DayChip(day: "Ngày 3", detail: "CN 14/12", isSelected: false) {}
                DayChip(day: "Ngày 4", detail: "T2 15/12", isSelected: false) {}
            }
            DayBlock(title: "Ngày 1", meta: "Thứ sáu 12/12 · 3 khoản", total: "1.250.000đ", isOpen: .constant(true)) {
                ListRow(title: "Vé cáp treo", value: "600.000đ")
                RowDivider()
                ListRow(title: "Ăn trưa", value: "650.000đ")
            }
            DayBlock(title: "Ngày 2", meta: "Thứ bảy 13/12 · 0 khoản", total: "0đ", isOpen: .constant(false)) { EmptyView() }
            ProfileCard(name: "Minh Lê", initials: "ML", subtitle: "minh@example.com")
            RootNavigationBar(items: [
                .init(id: 0, title: "Chuyến đi", icon: Icon.home, selectedIcon: Icon.homeFilled),
                .init(id: 1, title: "Thống kê", icon: Icon.stats, selectedIcon: Icon.statsFilled),
                .init(id: 2, title: "Cài đặt", icon: Icon.settings, selectedIcon: Icon.settingsFilled),
            ], selection: .constant(0))
        }
        .padding()
    }
    .background(AppColor.contentTray)
}
