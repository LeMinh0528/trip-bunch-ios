import SwiftUI

/// Extended FAB (DESIGN "fab"): 56pt pill, primary-container, 24pt icon + Label Large word, level 3.
public struct ExtendedFab: View {
    private let title: String
    private let icon: String
    private let action: () -> Void

    public init(_ title: String, icon: String = Icon.add, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: icon).font(.system(size: ComponentSize.icon, weight: .medium))
                Text(title).typeStyle(.labelLarge)
            }
            .padding(.leading, Spacing.lg)
            .padding(.trailing, 20)
            .frame(height: ComponentSize.fab)
            .foregroundStyle(AppColor.onPrimaryContainer)
            .background(AppColor.primaryContainer, in: Capsule())
            .fabShadow()
        }
        .buttonStyle(.plain)
    }
}

/// Round 56pt FAB (SCR-003 "+"): primary-container; while its menu is open it is a primary circle with "×".
public struct IconFab: View {
    private let accessibilityLabel: String
    private let isOpen: Bool
    private let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(accessibilityLabel: String, isOpen: Bool = false, action: @escaping () -> Void) {
        self.accessibilityLabel = accessibilityLabel
        self.isOpen = isOpen
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: reduceMotion && isOpen ? Icon.close : Icon.add)
                .font(.system(size: ComponentSize.icon, weight: .medium))
                .rotationEffect(.degrees(isOpen && !reduceMotion ? 45 : 0))
                .frame(width: ComponentSize.fab, height: ComponentSize.fab)
                .foregroundStyle(isOpen ? AppColor.onPrimary : AppColor.onPrimaryContainer)
                .background(isOpen ? AppColor.primary : AppColor.primaryContainer, in: Circle())
                .fabShadow()
        }
        .buttonStyle(.plain)
        // "+" turns 45° into "×", primary-container → primary, on the spring (`medium3`).
        .animation(Motion.spring(reduceMotion: reduceMotion), value: isOpen)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// One entry of the FAB menu.
public struct FabMenuItem: Identifiable {
    public let id: String
    public let icon: String
    public let title: String
    public let action: () -> Void

    public init(icon: String, title: String, action: @escaping () -> Void) {
        id = title
        self.icon = icon
        self.title = title
        self.action = action
    }
}

/// M3 Expressive FAB menu: scrim 32 % over the whole window (navigation bar included), 56pt primary-container pills
/// stacked right-aligned 4pt apart above the FAB, which becomes the primary "×". Place it as an overlay; it pins
/// itself bottom-trailing (16pt). The open menu is presented over the current context at the FAB's own position.
public struct FabMenu: View {
    private let isOpen: Bool
    private let openLabel: String
    private let closeLabel: String
    private let items: [FabMenuItem]
    private let onToggle: () -> Void
    @State private var fabFrame: CGRect = .zero
    @Environment(\.rootBarHidden) private var barHidden
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(isOpen: Bool, openLabel: String, closeLabel: String, items: [FabMenuItem], onToggle: @escaping () -> Void) {
        self.isOpen = isOpen
        self.openLabel = openLabel
        self.closeLabel = closeLabel
        self.items = items
        self.onToggle = onToggle
    }

    public var body: some View {
        IconFab(accessibilityLabel: openLabel, action: onToggle)
            .background(GeometryReader { proxy in
                Color.clear
                    .onAppear { fabFrame = proxy.frame(in: .global) }
                    .onChange(of: proxy.frame(in: .global)) { fabFrame = $0 }
            })
            .opacity(isOpen ? 0 : 1)
            .padding(.trailing, Spacing.lg)
            .padding(.bottom, Spacing.lg)
            // On a root screen the safe area includes the floating bar (FAB 16 above its top); with the bar scrolled
            // away it drops by the bar's clearance to system inset + 16. Reduce Motion: the bar only fades, FAB stays.
            .offset(y: barHidden && !reduceMotion ? RootNavigationBar.clearance : 0)
            .overCurrentContext(isPresented: Binding(get: { isOpen }, set: { if !$0 && isOpen { onToggle() } }), scales: false) {
                OpenFabMenu(fabFrame: fabFrame, closeLabel: closeLabel, items: items, onClose: onToggle)
            }
    }
}

/// The open state, drawn in window coordinates so the "×" lands exactly on the closed FAB.
private struct OpenFabMenu: View {
    let fabFrame: CGRect
    let closeLabel: String
    let items: [FabMenuItem]
    let onClose: () -> Void
    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let window = proxy.frame(in: .global)
            ZStack(alignment: .bottomTrailing) {
                AppColor.scrimOverlay
                    .onTapGesture(perform: onClose)
                    .accessibilityHidden(true)
                VStack(alignment: .trailing, spacing: Spacing.xs) {
                    if isExpanded || reduceMotion {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            Button(action: item.action) {
                                HStack(spacing: Spacing.md) {
                                    Image(systemName: item.icon).font(.system(size: ComponentSize.icon)).accessibilityHidden(true)
                                    Text(item.title).typeStyle(.titleMedium).lineLimit(1)
                                }
                                .padding(.leading, Spacing.lg)
                                .padding(.trailing, Spacing.xl)
                                .frame(height: ComponentSize.fab)
                                .foregroundStyle(AppColor.onPrimaryContainer)
                                .background(AppColor.primaryContainer, in: Capsule())
                                .fabShadow()
                            }
                            .buttonStyle(.plain)
                            // In: slide up 16 + scale 0.8 → 1 + fade on the spring, bottom item first, 30ms apart
                            // (`stagger.fabMenuOpen`). Reduce Motion: shown at once.
                            .transition(reduceMotion ? .identity : .scale(scale: 0.8, anchor: .bottomTrailing)
                                .combined(with: .offset(y: 16))
                                .combined(with: .opacity)
                                .animation(Motion.spring(reduceMotion: false)?
                                    .delay(Double(items.count - 1 - index) * Tokens.Motion.Stagger.fabMenuOpen)))
                        }
                        .padding(.bottom, Spacing.xs)
                    }
                    IconFab(accessibilityLabel: closeLabel, isOpen: isExpanded || reduceMotion, action: onClose)
                }
                .padding(.trailing, max(window.maxX - fabFrame.maxX, 0))
                .padding(.bottom, max(window.maxY - fabFrame.maxY, 0))
            }
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(Motion.spring(reduceMotion: reduceMotion)) { isExpanded = true } }
    }
}

#Preview("FAB") {
    ZStack {
        AppColor.contentTray.ignoresSafeArea()
        VStack(spacing: Spacing.xl) {
            ExtendedFab("Khoản chi") {}
            IconFab(accessibilityLabel: "Tạo hoặc tham gia chuyến đi") {}
        }
        FabMenu(isOpen: true, openLabel: "Mở", closeLabel: "Đóng", items: [
            FabMenuItem(icon: Icon.scanQr, title: "Quét mã QR") {},
            FabMenuItem(icon: Icon.link, title: "Dán link mời") {},
            FabMenuItem(icon: Icon.add, title: "Tạo chuyến đi") {},
        ]) {}
    }
}
