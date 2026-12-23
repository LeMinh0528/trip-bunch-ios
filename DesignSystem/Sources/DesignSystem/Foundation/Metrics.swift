import SwiftUI
import UIKit

/// `tokens.json` spacing (pt).
public enum Spacing {
    public static let xs: CGFloat = 4
    public static let sm: CGFloat = 8
    public static let md: CGFloat = 12
    public static let lg: CGFloat = 16
    public static let xl: CGFloat = 24
}

/// `tokens.json` shape: M3 scale + TripBunch custom radii (DESIGN "Shapes"), from the generated `Tokens.Shape`.
public enum Radius {
    public static let extraSmall = Tokens.Shape.extraSmall
    public static let sm = Tokens.Shape.small
    /// Balance direction icon, paid-card wallet icon, code tiles (`custom.directionIcon`).
    public static let icon = Tokens.Shape.Custom.directionIcon
    public static let md = Tokens.Shape.medium
    /// Menu items, big icon tiles, invite button icon (`custom.menuItem` / `largeIconTile`).
    public static let tile = Tokens.Shape.Custom.menuItem
    /// Fields, day blocks, range summary, dialog icon (M3 large; `custom.textField`).
    public static let lg = Tokens.Shape.large
    /// Invite friends button (`custom.invite`).
    public static let invite = Tokens.Shape.Custom.invite
    /// Ticket, profile card, ⋯ menu (`custom.ticket` / `custom.profileCard` / `custom.menu`).
    public static let xl = Tokens.Shape.Custom.menu
    /// Top corners of the content tray (`custom.contentTray`; 0 since design-01: flat header, no tray).
    public static let tray = Tokens.Shape.Custom.contentTray
    /// Cards, groups and lists on the surface (`custom.card`).
    public static let card = Tokens.Shape.Custom.card
    /// Dialog, top corners of bottom sheets (M3 extra large).
    public static let sheet = Tokens.Shape.extraLarge
}

/// `tokens.json` size (pt).
public enum ComponentSize {
    public static let topAppBar: CGFloat = 64
    public static let navigationBar: CGFloat = Tokens.Component.NavigationBar.height
    public static let tab: CGFloat = 48
    public static let button: CGFloat = 40
    public static let buttonMedium: CGFloat = 56
    public static let buttonExtraSmall: CGFloat = 32
    public static let iconButton: CGFloat = 48
    public static let fab: CGFloat = 56
    public static let chip: CGFloat = 32
    /// TripBunch field with the label inside (DESIGN "Inputs": 62).
    public static let field: CGFloat = 62
    /// Field without an inner label (wireframe `.field`: min-height 56).
    public static let fieldNoLabel: CGFloat = 56
    public static let segmented: CGFloat = 44
    public static let segmentedSmall: CGFloat = 36
    public static let listItemOneLine: CGFloat = 56
    public static let listItemTwoLine: CGFloat = 72
    public static let icon: CGFloat = 24
    /// Default inline icon (DESIGN "Biểu tượng": 20).
    public static let iconSmall: CGFloat = 20
    /// Icon inside buttons (18) and chips/tags (16).
    public static let iconButtonLabel: CGFloat = 18
    public static let iconChip: CGFloat = 16
    /// Icon of the secondary meta line (14).
    public static let iconMeta: CGFloat = 14
}

/// `tokens.json` motion (seconds), M3 easing curves; DESIGN "Chuyển động". Reduce Motion: no move / scale / bounce /
/// loop, fades ≤ short3.
public enum Motion {
    public static let short2 = Tokens.Motion.short2
    public static let short3 = Tokens.Motion.short3
    public static let short4 = Tokens.Motion.short4
    public static let medium1 = Tokens.Motion.medium1
    public static let medium2 = Tokens.Motion.medium2
    public static let medium3 = Tokens.Motion.medium3
    public static let medium4 = Tokens.Motion.medium4
    public static let long2 = Tokens.Motion.long2
    /// Kept for existing callers: `short4` / `medium2`.
    public static let short: Double = short4
    public static let medium: Double = medium2

    /// In-place change (`standard`); nil when Reduce Motion is on (update instantly).
    public static func standard(reduceMotion: Bool, duration: Double = medium2) -> Animation? {
        reduceMotion ? nil : curve(Tokens.Motion.Easing.standard, duration)
    }

    /// Things entering (`emphasizedDecelerate`): dialog, menu, snackbar. Reduce Motion: a short3 fade.
    public static func enter(reduceMotion: Bool, duration: Double = medium2) -> Animation {
        reduceMotion ? .linear(duration: short3) : curve(Tokens.Motion.Easing.emphasizedDecelerate, duration)
    }

    /// Things leaving: fades use `standardAccelerate` short3, moves `emphasizedAccelerate` short4.
    public static func exit(reduceMotion: Bool, moves: Bool = false) -> Animation {
        if reduceMotion || !moves { return curve(Tokens.Motion.Easing.standardAccelerate, short3) }
        return curve(Tokens.Motion.Easing.emphasizedAccelerate, short4)
    }

    /// Fade kept even with Reduce Motion (≤ short3): root switch "fade through", content swaps.
    public static func fade(duration: Double = short3) -> Animation { curve(Tokens.Motion.Easing.standard, duration) }

    /// `easing.spring` (ζ 0.8, response 0.35); nil with Reduce Motion.
    public static func spring(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: Tokens.Motion.Spring.response, dampingFraction: Tokens.Motion.Spring.dampingFraction)
    }

    private static func curve(_ bezier: CubicBezier, _ duration: Double) -> Animation {
        .timingCurve(bezier.x1, bezier.y1, bezier.x2, bezier.y2, duration: duration)
    }
}

/// Minimum touch target (NFR-07: 44pt on iOS; DESIGN icon buttons 48).
public enum TouchTarget {
    public static let minimum: CGFloat = 44
    /// List rows (M3 one-line item).
    public static let row: CGFloat = 56
}

/// Shadow vocabulary of DESIGN "Elevation & Depth", from the generated `Tokens.Elevation` (CSS `x y blur spread`;
/// SwiftUI radius ≈ blur / 2). Dark (DESIGN "Giao diện tối"): cards get a 1pt outline-variant ring and black shadows,
/// the tray its own shadow, M3 levels a stronger alpha.
public enum Elevation: Sendable {
    /// Soft teal-tinted shadow of cards and groups on the tray (`elevation.card`).
    case card
    /// M3 level 1–3 (bottom sheet / empty illustration / FAB, snackbar).
    case level1, level2, level3
    /// Deep teal shadow of the ⋯ menu.
    case menu
    /// Deep teal shadow of dialogs.
    case dialog
    /// Small shadow of the dialog icon tile and illustration tiles (`elevation.tile`).
    case small
    /// Upward shadow separating the content tray from the header band.
    case tray
    /// Lift of the selected segment thumb.
    case segment
    /// Round "›" button of the balance card.
    case balanceGo
    /// Upward shadow of the Wishlist selection bar.
    case selectionBar
    /// App icon artwork.
    case appIcon

    fileprivate func layers(isDark: Bool) -> [ShadowLayer] {
        typealias E = Tokens.Elevation
        switch self {
        case .card: return isDark ? E.Dark.card : E.card
        case .level1: return isDark ? Self.darker(E.level1) : E.level1
        case .level2: return isDark ? Self.darker(E.level2) : E.level2
        case .level3: return isDark ? Self.darker(E.level3) : E.level3
        case .menu: return E.menu
        case .dialog: return E.dialog
        case .small: return E.tile
        case .tray: return isDark ? E.Dark.contentTray : E.contentTray
        case .segment:
            // Dark: the thumb casts a black shadow.
            return isDark ? E.segmentedThumb.map {
                ShadowLayer(x: $0.x, y: $0.y, blur: $0.blur, spread: $0.spread, color: 0x000000, alpha: $0.alpha)
            } : E.segmentedThumb
        case .balanceGo: return E.balanceGo
        case .selectionBar: return E.selectionBar
        case .appIcon: return E.appIcon
        }
    }

    /// M3 levels in dark: alpha .30 / .15 → .50 / .30 (`elevation.dark.m3Levels`).
    private static func darker(_ layers: [ShadowLayer]) -> [ShadowLayer] {
        layers.enumerated().map { index, layer in
            ShadowLayer(
                x: layer.x, y: layer.y, blur: layer.blur, spread: layer.spread, color: layer.color,
                alpha: Tokens.Elevation.Dark.m3Alpha[min(index, Tokens.Elevation.Dark.m3Alpha.count - 1)]
            )
        }
    }
}

private struct ElevationModifier: ViewModifier {
    let level: Elevation
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let layers = level.layers(isDark: colorScheme == .dark)
        // A blur-less spread layer is a ring (`0 0 0 1px …`); SwiftUI shadows have no spread.
        let ring = layers.first { $0.blur == 0 && $0.spread > 0 }
        let shadows = layers.filter { !($0.blur == 0 && $0.spread > 0) }
        content
            .background {
                if let ring {
                    RoundedRectangle(cornerRadius: cornerRadius + ring.spread)
                        .fill(Self.color(ring))
                        .padding(-ring.spread)
                }
            }
            // One shadow for the flattened view: without it every tile and avatar inside a card casts its own.
            .compositingGroup()
            .shadow(color: Self.color(shadows, 0), radius: Self.radius(shadows, 0), x: 0, y: Self.y(shadows, 0))
            .shadow(color: Self.color(shadows, 1), radius: Self.radius(shadows, 1), x: 0, y: Self.y(shadows, 1))
            .shadow(color: Self.color(shadows, 2), radius: Self.radius(shadows, 2), x: 0, y: Self.y(shadows, 2))
    }

    private static func color(_ layer: ShadowLayer) -> Color { Color(uiColor: UIColor(hex: layer.color)).opacity(layer.alpha) }
    private static func color(_ layers: [ShadowLayer], _ index: Int) -> Color {
        index < layers.count ? color(layers[index]) : .clear
    }
    private static func radius(_ layers: [ShadowLayer], _ index: Int) -> CGFloat { index < layers.count ? layers[index].blur / 2 : 0 }
    private static func y(_ layers: [ShadowLayer], _ index: Int) -> CGFloat { index < layers.count ? layers[index].y : 0 }
}

extension View {
    /// Applies a DESIGN shadow; `cornerRadius` shapes the dark card ring.
    public func elevation(_ level: Elevation, cornerRadius: CGFloat = Radius.md) -> some View {
        modifier(ElevationModifier(level: level, cornerRadius: cornerRadius))
    }

    /// Card shadow (`elevation.card`): cards and grouped lists on the tray. Not inside sheets/dialogs.
    public func panelShadow(cornerRadius: CGFloat = Radius.md) -> some View { elevation(.card, cornerRadius: cornerRadius) }

    /// Card chrome of design-01 (DESIGN "Thẻ"): 1pt outline-variant inner border, no shadow. Cards, groups and lists
    /// on the surface only; inside sheets and dialogs cards have no border.
    public func cardOutline(cornerRadius: CGFloat = Radius.card) -> some View {
        overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(AppColor.outlineVariant, lineWidth: 1))
    }

    /// FAB shadow (`elevation.fab`: primary 30 % + ink 20 %; dark: black 45 %). Secondary FABs (chat) use it alone.
    public func fabShadow() -> some View { modifier(FabShadowModifier(ring: Circle?.none)) }

    /// Snackbar shadow (`color.snackbar.derived.shadow`; dark: black 45 %).
    func snackbarShadow() -> some View {
        modifier(FabShadowModifier(ring: Circle?.none, light: Tokens.Elevation.snackbar, dark: Tokens.Elevation.Dark.snackbar))
    }

    /// In-app banner shadow (`elevation.inAppBanner`; dark: black 45 %).
    func inAppBannerShadow() -> some View {
        modifier(FabShadowModifier(ring: Circle?.none, light: Tokens.Elevation.inAppBanner, dark: Tokens.Elevation.Dark.inAppBanner))
    }

    /// Main FAB chrome (`component.fab`): a 2pt ring in the surface colour around `ring` that separates the FAB from
    /// the blue balance card it floats over, then the FAB shadow.
    public func fabShadow<S: InsettableShape>(ring: S) -> some View { modifier(FabShadowModifier(ring: ring)) }

    /// 1pt white 5 % rim of dialogs, menus and sheets in dark (`elevation.dark.overlayRim`); nothing in light.
    public func overlayRim(cornerRadius: CGFloat) -> some View {
        overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(AppColor.overlayRim, lineWidth: Tokens.Elevation.Dark.overlayRimWidth))
    }
}

private struct FabShadowModifier<S: InsettableShape>: ViewModifier {
    let ring: S?
    var light = Tokens.Elevation.fab
    var dark = Tokens.Elevation.Dark.fab
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let layers = colorScheme == .dark ? dark : light
        content
            .background { if let ring { ring.inset(by: -Tokens.Component.Fab.ring).fill(AppColor.surface) } }
            .compositingGroup()
            .shadow(color: color(layers, 0), radius: radius(layers, 0), x: 0, y: y(layers, 0))
            .shadow(color: color(layers, 1), radius: radius(layers, 1), x: 0, y: y(layers, 1))
    }

    private func color(_ layers: [ShadowLayer], _ i: Int) -> Color {
        i < layers.count ? Color(uiColor: UIColor(hex: layers[i].color)).opacity(layers[i].alpha) : .clear
    }
    private func radius(_ layers: [ShadowLayer], _ i: Int) -> CGFloat { i < layers.count ? layers[i].blur / 2 : 0 }
    private func y(_ layers: [ShadowLayer], _ i: Int) -> CGFloat { i < layers.count ? layers[i].y : 0 }
}

