import SwiftUI

/// `tokens.json` spacing (pt).
public enum Spacing {
    public static let xs: CGFloat = 4
    public static let sm: CGFloat = 8
    public static let md: CGFloat = 12
    public static let lg: CGFloat = 16
    public static let xl: CGFloat = 24
}

/// `tokens.json` radius + DESIGN.md roles not yet tokenised (icon, fab).
public enum Radius {
    public static let sm: CGFloat = 8
    /// Gap: icon tiles, small buttons (DESIGN `rounded.icon`).
    public static let icon: CGFloat = 10
    public static let md: CGFloat = 12
    public static let lg: CGFloat = 16
    /// Gap: extended FAB (DESIGN `rounded.fab`).
    public static let fab: CGFloat = 18
    public static let sheet: CGFloat = 22
}

/// `tokens.json` motion (ms → s).
public enum Motion {
    public static let short: Double = 0.150
    public static let medium: Double = 0.250

    /// Ease-out for state changes; nil when Reduce Motion is on (update instantly).
    public static func standard(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: medium)
    }
}

/// Minimum touch target (NFR-07: 44pt on iOS).
public enum TouchTarget {
    public static let minimum: CGFloat = 44
    /// Grouped list rows (DESIGN: ≥ 48).
    public static let row: CGFloat = 48
}

extension View {
    /// DESIGN "Panel" shadow: cards and grouped lists.
    public func panelShadow() -> some View {
        shadow(color: Color.black.opacity(0.05), radius: 1, x: 0, y: 1)
            .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
    }

    /// DESIGN "FAB" shadow, teal-tinted.
    public func fabShadow() -> some View {
        shadow(color: AppColor.primary.opacity(0.3), radius: 10, x: 0, y: 8)
    }
}
