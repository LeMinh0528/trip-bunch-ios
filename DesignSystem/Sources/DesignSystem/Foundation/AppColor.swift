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
    /// Segmented track (design-01, every placement): surface-container-high, no ring.
    public static let segmentTrack = surfaceContainerHigh
    /// Selected segment: white pill (dark: the card colour — design-01 sets surface-container-lowest = card in dark).
    public static let segmentThumb = card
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

    /// Google sign-in button: card / on-surface / outline; dark = Google's own dark style
    /// (`color.onboarding.googleButtonDark`: #131314 fill, #8E918F border, #E3E3E3 text — brand values, not roles).
    public static let googleButton = pick(card, Color(uiColor: UIColor(hex: 0x131314)))
    public static let onGoogleButton = pick(onSurface, Color(uiColor: UIColor(hex: 0xE3E3E3)))
    public static let googleButtonStroke = pick(outline, Color(uiColor: UIColor(hex: 0x8E918F)))

    /// Guest banner (SCR-003, 2026-12-19): white card (dark surface-container-low), outlined.
    public static let guestBanner = pick(surfaceContainerLowest, surfaceContainerLow)
    /// Root header action (calendar) on the sky (`component.rootHeaderAction`): surface-container-lowest 80 % with a
    /// primary 10 % ring (dark: white 6 %, no ring).
    public static let rootHeaderAction = pick(alpha(surfaceContainerLowest, 0.80, dark: 0.80), Color.white.opacity(0.06))
    public static let rootHeaderActionRing = alpha(primary, 0.10, dark: 0)
    /// Flat navigation bar of the root screens: the card colour (`--nav-bg`: white, dark #1A1F2A).
    public static let navigationBar = card

    /// Main FAB: primary (dark `component.fab.darkBackground` #3B5BB0 — the light primary is too pale for white text);
    /// its icon and word are white in both themes.
    public static let onFab = Color.white

    /// Balance card (`balanceOwed` / `balanceDebt`, DESIGN "Thẻ số dư"): white text; secondary lines white 86 %,
    /// icon tile white 16 %, hint rule white 22 %, the "›" disc 18 % white mixed into the card colour.
    public static func balanceCard(isDebt: Bool) -> Color { isDebt ? balanceDebt : balanceOwed }
    public static let onBalanceCard = Color.white
    public static let onBalanceCardMuted = Color.white.opacity(Tokens.Component.BalanceCard.mutedAlpha)
    public static let balanceIconTile = Color.white.opacity(Tokens.Component.BalanceCard.iconTileAlpha)
    public static let balanceHintRule = Color.white.opacity(Tokens.Component.BalanceCard.hintLineAlpha)
    public static func balanceGoDisc(isDebt: Bool) -> Color {
        let mix = Tokens.Component.BalanceCard.goDiscMix
        return blend(balanceCard(isDebt: isDebt), .white, mix, dark: mix)
    }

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
