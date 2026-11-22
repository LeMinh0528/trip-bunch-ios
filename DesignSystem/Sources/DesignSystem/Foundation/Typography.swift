import SwiftUI
import UIKit

/// Type roles. Sizes from tokens.json (`typography.*`); roles marked "gap" exist only in DESIGN.md.
public enum TypeStyle: Sendable {
    /// 32/800 tabular — the user's own balance (tokens `amountLarge`).
    case amountLarge
    /// 26/800 tabular — other headline figures (gap: DESIGN `amount-large`).
    case amountMedium
    /// 22/800 — screen titles in body content (tokens `titleLarge`).
    case titleLarge
    /// 20/800 — trip name inside the band (gap: DESIGN `title-hero`).
    case titleHero
    /// 17/700 — top bar titles, card titles (tokens `title`).
    case title
    /// 16/400 (tokens `body`).
    case body
    /// 16/700 — buttons, emphasised rows (gap).
    case bodyStrong
    /// 13/700 muted section labels; form labels (tokens `label`).
    case label
    /// 12/400 (tokens `caption`).
    case caption
    /// 11/600 — tags, badges, chart labels (gap: DESIGN `micro`).
    case micro

    var size: CGFloat {
        switch self {
        case .amountLarge: 32
        case .amountMedium: 26
        case .titleLarge: 22
        case .titleHero: 20
        case .title: 17
        case .body, .bodyStrong: 16
        case .label: 13
        case .caption: 12
        case .micro: 11
        }
    }

    var weight: Font.Weight {
        switch self {
        case .amountLarge, .amountMedium, .titleLarge, .titleHero: .heavy
        case .title, .bodyStrong, .label: .bold
        case .micro: .semibold
        case .body, .caption: .regular
        }
    }

    var relativeTo: Font.TextStyle {
        switch self {
        case .amountLarge, .amountMedium: .largeTitle
        case .titleLarge, .titleHero: .title2
        case .title: .headline
        case .body, .bodyStrong: .body
        case .label: .subheadline
        case .caption: .caption
        case .micro: .caption2
        }
    }

    var isTabular: Bool { self == .amountLarge || self == .amountMedium }

    /// Be Vietnam Pro when bundled, SF Pro otherwise (tokens `fallbackIos`).
    func font(size: CGFloat) -> Font {
        let name = switch weight {
        case .heavy: "BeVietnamPro-ExtraBold"
        case .bold: "BeVietnamPro-Bold"
        case .semibold: "BeVietnamPro-SemiBold"
        default: "BeVietnamPro-Regular"
        }
        if UIFont(name: name, size: size) != nil { return .custom(name, fixedSize: size) }
        return .system(size: size, weight: weight)
    }
}

private struct TypeStyleModifier: ViewModifier {
    let style: TypeStyle
    @ScaledMetric private var size: CGFloat

    init(style: TypeStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        content.font(style.font(size: size)).monospacedDigit()
    }
}

extension View {
    /// Applies a type role with Dynamic Type scaling and tabular figures.
    public func typeStyle(_ style: TypeStyle) -> some View { modifier(TypeStyleModifier(style: style)) }
}
