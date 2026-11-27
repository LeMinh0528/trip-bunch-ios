import SwiftUI
import UIKit

/// Material 3 colour roles of `tokens.json` (`color.light` / `color.dark`), resolved per trait collection.
/// The roles themselves are generated into `ColorTokens.swift` (`scripts/gen_tokens.py`); this file only holds the
/// derived values DESIGN.md builds from them (opacities and mixes of a role, never a new hex), light and dark
/// (DESIGN "Giao diện tối").
public enum AppColor {
    private typealias C = Tokens.Component

    /// Secondary line on primary surfaces (profile card, invite button): on-primary 78 %.
    public static let onPrimaryMuted = alpha(onPrimary, C.Invite.mutedMix, dark: C.Invite.mutedMix)
    /// Modal scrim: `scrim` at 32 % (dark 56 %) — dialogs, sheets, open FAB menu.
    public static let scrimOverlay = alpha(scrim, 0.32, dark: Tokens.Elevation.Dark.scrim)
    /// Segmented track placed on the content tray: primary 9 % (dark 8 %).
    public static let segmentTrack = alpha(primary, C.Segmented.trayTint, dark: C.Segmented.trayTintDark)
    /// Inner 1pt ring of the segmented track on the tray: primary 14 % (dark 16 %).
    public static let segmentTrackStroke = alpha(primary, C.Segmented.trayRing, dark: C.Segmented.trayRingDark)
    /// Segmented track inside the header band: white 62 % (dark: black 28 %, `segmented.bandAlphaDark`).
    public static let segmentTrackOnBand = dynamic(0xFFFFFF, 0x000000, lightAlpha: C.Segmented.bandAlpha, darkAlpha: 0.28)
    /// Segmented track inside a card or sheet: white with an outline-variant ring (dark: surface).
    public static let segmentTrackInCard = pick(surfaceContainerLowest, surface)
    /// Field with an error: error-container 35 % (dark 22 %) over the card.
    public static let fieldErrorFill = alpha(errorContainer, C.TextField.errorWash, dark: C.TextField.errorWashDark)
    /// Disabled filled button: on-surface 10 % (dark 12 %) container, 38 % content (`stateLayer`).
    public static let disabledContainer = alpha(onSurface, 0.10, dark: 0.12)
    public static let disabledContent = onSurface.opacity(0.38)
    /// Rejected-sync row tint (E5): error-container 40 %.
    public static let rejectedRow = errorContainer.opacity(0.40)
    /// Guest sign-in card: warning-container 45 % over the card.
    public static let guestCard = warningContainer.opacity(C.GuestCard.warningMix)
    /// Danger row tile (delete, leave): error-container (dark: 60 % over the card).
    public static let dangerTile = alpha(errorContainer, 1, dark: 0.60)
    /// Favourite star when on (DESIGN "Thẻ chuyến đi": `tripCard.favoriteStarColor` = trip amber).
    public static let favorite = trip(.amber)

    /// Dialog card: white (dark: surface-container-high).
    public static let dialogSurface = pick(surfaceContainerLowest, surfaceContainerHigh)
    /// Secondary / Huỷ pill of a dialog: surface-container-high (dark: highest).
    public static let dialogSecondary = pick(surfaceContainerHigh, surfaceContainerHighest)
    /// Icon tile of a dialog and the front tile of illustrations: white (dark: surface-container-highest).
    public static let raisedTile = pick(surfaceContainerLowest, surfaceContainerHighest)
    /// Pressed / focused ⋯ menu item: surface-container-low (dark: highest).
    public static let menuItemPressed = pick(surfaceContainerLow, surfaceContainerHighest)
    /// Unselected cell of a picker grid on a sheet (icon picker): surface (dark: surface-container-high).
    public static let pickerCell = pick(surface, surfaceContainerHigh)
    /// Settings profile card: primary block (dark: primary-container, primary is too bright for a big block).
    public static let profileCard = pick(primary, primaryContainer)
    public static let onProfileCard = pick(onPrimary, onPrimaryContainer)
    /// Light rim of dialogs, menus and sheets in dark (`elevation.dark.overlayRim`); clear in light.
    public static let overlayRim = dynamic(0xFFFFFF, 0xFFFFFF, lightAlpha: 0, darkAlpha: Tokens.Elevation.Dark.overlayRimAlpha)

    /// Floating navigation bar: warning-container 14 % over surface-container-lowest, warm cream (dark:
    /// surface-container-high) — `component.navigationBar.background`.
    /// Guest banner (SCR-003): secondary container 55 % over the lowest surface (dark: 40 % over surface container).
    public static let guestBanner = blend(pick(surfaceContainerLowest, surfaceContainer), secondaryContainer, 0.55, dark: 0.40)
    public static let navigationBar = pick(blend(surfaceContainerLowest, warningContainer, 0.14, dark: 0.14), surfaceContainerHigh)
    /// Shadow tone of the navigation bar: deep teal `#00282C` (dark: black).
    static let navigationBarShadow = dynamic(0x00282C, 0x000000)

    /// Snackbar error icon on the inverse surface (`inverseError`).
    public static let snackbarAlert = inverseError

    /// `color.trip.*` (proposal values); graphite and slate are lifted in dark (`trip.dark`).
    public static func trip(_ key: TripTint) -> Color { dynamic(key.hex, key.darkHex) }

    /// Trip icon tile: 16 % of the trip colour over white (dark: 26 % over the card) — `assets.tripIcons.containerMix`.
    public static func tripContainer(_ key: TripTint) -> Color {
        blend(card, trip(key), Tokens.TripIcon.ContainerMix.light, dark: Tokens.TripIcon.ContainerMix.dark)
    }

    /// Trip icon glyph: 72 % trip colour + 28 % black (dark: 62 % + 38 % white) — `assets.tripIcons.glyphMix`.
    public static func tripGlyph(_ key: TripTint) -> Color {
        let base = trip(key)
        let tone = dynamic(0x000000, 0xFFFFFF)
        return blend(base, tone, 0.28, dark: 0.38)
    }

    // MARK: - Builders

    static func dynamic(_ light: UInt32, _ dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(uiColor: UIColor {
            $0.userInterfaceStyle == .dark
                ? UIColor(hex: dark).withAlphaComponent(darkAlpha) : UIColor(hex: light).withAlphaComponent(lightAlpha)
        })
    }

    /// `base` at `light` opacity, or `dark` opacity in dark mode.
    static func alpha(_ base: Color, _ light: CGFloat, dark: CGFloat) -> Color {
        let ui = UIColor(base)
        return Color(uiColor: UIColor { trait in
            ui.resolvedColor(with: trait).withAlphaComponent(trait.userInterfaceStyle == .dark ? dark : light)
        })
    }

    /// One role in light, another in dark.
    static func pick(_ light: Color, _ dark: Color) -> Color {
        let lightUI = UIColor(light), darkUI = UIColor(dark)
        return Color(uiColor: UIColor { trait in
            (trait.userInterfaceStyle == .dark ? darkUI : lightUI).resolvedColor(with: trait)
        })
    }

    /// Opaque mix: `over` at `light` share over `base` (`dark` share in dark mode).
    static func blend(_ base: Color, _ over: Color, _ light: CGFloat, dark: CGFloat) -> Color {
        let baseUI = UIColor(base), overUI = UIColor(over)
        return Color(uiColor: UIColor { trait in
            let share = trait.userInterfaceStyle == .dark ? dark : light
            var b = (r: CGFloat(0), g: CGFloat(0), b: CGFloat(0), a: CGFloat(0))
            var o = b
            baseUI.resolvedColor(with: trait).getRed(&b.r, green: &b.g, blue: &b.b, alpha: &b.a)
            overUI.resolvedColor(with: trait).getRed(&o.r, green: &o.g, blue: &o.b, alpha: &o.a)
            return UIColor(
                red: b.r + (o.r - b.r) * share, green: b.g + (o.g - b.g) * share, blue: b.b + (o.b - b.b) * share, alpha: 1
            )
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
