import CoreText
import SwiftUI
import UIKit

/// Material 3 type scale of `tokens.json` 0.6.0 (`typography.*`) set in Lexend (bundled, Vietnamese
/// subset, 400/500/600/700). Roles marked "DESIGN" are TripBunch roles from DESIGN.md "Typography".
public enum TypeStyle: Sendable {
    /// 36/44 700 tabular — the user's own balance, Đã thanh toán, trip count on the ticket.
    case displaySmall
    /// 30/36 700 −0.02em — large top app bar of the root screens; auth titles in content.
    case headlineMedium
    /// 24/30 700 −0.01em — trip name in the medium top app bar.
    case headlineSmall
    /// 22/28 600 −0.01em — small top app bar title, name on the profile card.
    case titleLarge
    /// 20/28 700 — dialog title (DESIGN).
    case dialogTitle
    /// 18/26 600 — sheet titles (`titleSheet`).
    case titleSheet
    /// 17/24 500 — medium buttons, FAB menu items, the period being viewed.
    case titleMedium
    /// 17/24 600 — card titles (`titleMediumEmphasis`).
    case titleCard
    /// 16/22 600 — month name of the range calendar (`titleMonth`).
    case titleMonth
    /// 16/22 600 — balance card label, invite button title (`balanceLabel`).
    case balanceLabel
    /// 16/21 600 — the one sentence of a stats empty card (`emptyCardText`).
    case emptyCardText
    /// 15/20 500 — tab labels, list subheaders.
    case titleSmall
    /// 17/24 400 — field values.
    case bodyLarge
    /// 15/20 400 — list items, running text, snackbar, banner.
    case bodyMedium
    /// 13/18 400 — secondary lines, captions, field errors.
    case bodySmall
    /// 15/20 600 — buttons, chips, segments.
    case labelLarge
    /// 13/18 500 — navigation bar, tags, field labels.
    case labelMedium
    /// 12/16 500 — badges, chart and timeline axis labels.
    case labelSmall
    /// 24/32 700 tabular — stat tile figures, ticket stub numbers (DESIGN "Số liệu nổi bật").
    case figureLarge
    /// 17/24 700 tabular — totals of sheets, day blocks, split figures (DESIGN "Số liệu nổi bật").
    case figureMedium

    var size: CGFloat {
        switch self {
        case .displaySmall: 36
        case .headlineMedium: 30
        case .headlineSmall, .figureLarge: 24
        case .titleLarge: 22
        case .dialogTitle: 20
        case .titleSheet: 18
        case .titleMedium, .titleCard, .bodyLarge, .figureMedium: 17
        case .titleMonth, .balanceLabel, .emptyCardText: 16
        case .titleSmall, .bodyMedium, .labelLarge: 15
        case .bodySmall, .labelMedium: 13
        case .labelSmall: 12
        }
    }

    var lineHeight: CGFloat {
        switch self {
        case .displaySmall: 44
        case .headlineMedium: 36
        case .headlineSmall: 30
        case .figureLarge: 32
        case .titleLarge, .dialogTitle: 28
        case .titleSheet: 26
        case .titleMedium, .titleCard, .bodyLarge, .figureMedium: 24
        case .titleMonth, .balanceLabel: 22
        case .emptyCardText: 21
        case .titleSmall, .bodyMedium, .labelLarge: 20
        case .bodySmall, .labelMedium: 18
        case .labelSmall: 16
        }
    }

    var weight: Font.Weight {
        switch self {
        case .displaySmall, .headlineMedium, .headlineSmall, .dialogTitle, .figureLarge, .figureMedium: .bold
        case .titleLarge, .titleSheet, .titleCard, .titleMonth, .balanceLabel, .emptyCardText, .labelLarge: .semibold
        case .titleMedium, .titleSmall, .labelMedium, .labelSmall: .medium
        case .bodyLarge, .bodyMedium, .bodySmall: .regular
        }
    }

    /// Letter spacing in pt (tokens give px or em; −0.01em for figures).
    var tracking: CGFloat {
        switch self {
        case .displaySmall, .headlineMedium: -0.02 * size
        case .headlineSmall, .titleLarge, .figureLarge, .figureMedium: -0.01 * size
        case .labelLarge: 0.1
        case .bodyLarge: 0.15
        case .labelMedium, .labelSmall: 0.3
        case .bodyMedium: 0.1
        case .bodySmall: 0.2
        default: 0
        }
    }

    var relativeTo: Font.TextStyle {
        switch self {
        case .displaySmall, .headlineMedium: .largeTitle
        case .headlineSmall, .figureLarge: .title
        case .titleLarge, .dialogTitle: .title2
        case .titleSheet: .title3
        case .titleMedium, .titleCard, .titleMonth, .figureMedium, .balanceLabel, .emptyCardText: .headline
        case .bodyLarge: .body
        case .titleSmall, .bodyMedium, .labelLarge: .subheadline
        case .bodySmall, .labelMedium: .caption
        case .labelSmall: .caption2
        }
    }

    /// Natural line height of the font file at `size` (ascender + descender + gap).
    func naturalLineHeight(size: CGFloat) -> CGFloat {
        _ = FontRegistry.registerOnce
        return (UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size)).lineHeight
    }

    private var fontName: String {
        switch weight {
        case .bold: "Lexend-Bold"
        case .semibold: "Lexend-SemiBold"
        case .medium: "Lexend-Medium"
        default: "Lexend-Regular"
        }
    }

    public func font(size: CGFloat) -> Font {
        _ = FontRegistry.registerOnce
        let name = fontName
        // tokens `typography.family.fallback`: system font when the bundled file failed to register.
        if UIFont(name: name, size: size) != nil { return .custom(name, fixedSize: size) }
        return .system(size: size, weight: weight)
    }
}

/// Registers the bundled Lexend files (a package cannot use `UIAppFonts`).
enum FontRegistry {
    static let registerOnce: Void = {
        for name in ["Lexend-Regular", "Lexend-Medium", "Lexend-SemiBold", "Lexend-Bold"] {
            guard let url = Bundle.module.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()
}

private struct TypeStyleModifier: ViewModifier {
    let style: TypeStyle
    @ScaledMetric private var size: CGFloat

    init(style: TypeStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        let scale = size / style.size
        // CSS line box: `lineSpacing` sets the gap between lines, half-leading above/below keeps one line at the
        // token line height (18 for 13/18…) instead of the font's natural ~1.26 × size.
        let leading = max(0, style.lineHeight * scale - style.naturalLineHeight(size: size))
        content
            .font(style.font(size: size))
            .tracking(style.tracking)
            .lineSpacing(leading)
            .padding(.vertical, leading / 2)
            .monospacedDigit()
    }
}

extension View {
    /// Applies a type role with Dynamic Type scaling and tabular figures (DESIGN "Tabular Money Rule").
    public func typeStyle(_ style: TypeStyle) -> some View { modifier(TypeStyleModifier(style: style)) }
}

/// A TypeStyle face at a custom size / line height (root header title, band segments), scaled with Dynamic Type.
private struct FaceModifier: ViewModifier {
    let face: TypeStyle
    let lineHeight: CGFloat
    let tracking: CGFloat
    @ScaledMetric private var size: CGFloat

    init(face: TypeStyle, size: CGFloat, lineHeight: CGFloat, tracking: CGFloat) {
        self.face = face
        self.lineHeight = lineHeight
        self.tracking = tracking
        _size = ScaledMetric(wrappedValue: size, relativeTo: face.relativeTo)
    }

    func body(content: Content) -> some View {
        content.font(face.font(size: size)).tracking(tracking).lineSpacing(max(0, lineHeight - size) / 2)
    }
}

extension View {
    /// `face`'s weight and family at `size` / `lineHeight` (pt); `tracking` in pt.
    public func typeFace(_ face: TypeStyle, size: CGFloat, lineHeight: CGFloat, tracking: CGFloat = 0) -> some View {
        modifier(FaceModifier(face: face, size: size, lineHeight: lineHeight, tracking: tracking))
    }
}
