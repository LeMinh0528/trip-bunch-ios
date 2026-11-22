import SwiftUI
import UIKit

/// Semantic colours from `tokens.json` (`color.light` / `color.dark`), resolved per trait collection.
public enum AppColor {
    public static let primary = dynamic(0x0F5257, 0x5FB8B0)
    public static let primaryContainer = dynamic(0xDDEBEA, 0x123B3D)
    public static let onPrimary = dynamic(0xFFFFFF, 0x062625)
    public static let onPrimaryMuted = dynamic(0xB9D3D1, 0x9CC9C4)
    public static let onPrimaryContainer = dynamic(0x0B3F43, 0xCDE7E4)
    public static let background = dynamic(0xF3F6F6, 0x0D1515)
    public static let surface = dynamic(0xFFFFFF, 0x162120)
    public static let onSurface = dynamic(0x13201F, 0xE6EEED)
    public static let onSurfaceMuted = dynamic(0x5F6E6D, 0x9AABA9)
    public static let outline = dynamic(0xE3EAEA, 0x26332F)
    public static let positive = dynamic(0x0B7F3D, 0x3FCB7A)
    public static let negative = dynamic(0xD13438, 0xFF7A7E)
    public static let negativeContainer = dynamic(0xFDECEC, 0x3A1D1E)
    public static let warning = dynamic(0xF5A524, 0xF5B544)
    public static let warningContainer = dynamic(0xFFF3DC, 0x3A2C10)
    public static let onWarningContainer = dynamic(0x7A4B00, 0xFFD98A)
    public static let visited = dynamic(0x0B7F3D, 0x3FCB7A)
    /// Design-system gap: modal scrim rgba(11,30,29,.45) from DESIGN.md, not yet in tokens.json.
    public static let scrim = Color(red: 11 / 255, green: 30 / 255, blue: 29 / 255).opacity(0.45)
    /// Design-system gap: unchecked radio/checkbox stroke #B8C6C5 (DESIGN.md).
    public static let controlStroke = dynamic(0xB8C6C5, 0x4A5A58)

    /// `color.trip.*` (proposal values, tokens.json).
    public static func trip(_ key: TripTint) -> Color {
        let hex: UInt32 = switch key {
        case .red: 0xE5484D
        case .orange: 0xE0892B
        case .amber: 0xEE9A1A
        case .yellow: 0xE2B203
        case .lime: 0x7CB518
        case .green: 0x2E9E5B
        case .emerald: 0x0F9F74
        case .teal: 0x1A9C93
        case .cyan: 0x0EA5C6
        case .sky: 0x3B9AE8
        case .blue: 0x2F6FED
        case .indigo: 0x4F5BD5
        case .violet: 0x7C5CDB
        case .purple: 0xA24FCF
        case .fuchsia: 0xC944B8
        case .pink: 0xD9468C
        case .rose: 0xE25A73
        case .brown: 0x9A6B4A
        case .slate: 0x5D7287
        case .graphite: 0x3C4448
        }
        return Color(uiColor: UIColor(hex: hex))
    }

    /// `containerMix`: 16 % of the trip colour over surface.
    public static func tripContainer(_ key: TripTint) -> Color { trip(key).opacity(0.16) }

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

/// The 20 `color.trip.*` tokens. Same keys as the trip colour of the domain; the app maps one to the other.
public enum TripTint: String, Sendable, CaseIterable {
    case red, orange, amber, yellow, lime, green, emerald, teal, cyan, sky
    case blue, indigo, violet, purple, fuchsia, pink, rose, brown, slate, graphite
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
