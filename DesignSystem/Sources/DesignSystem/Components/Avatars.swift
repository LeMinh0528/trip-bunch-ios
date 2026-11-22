import SwiftUI

/// Letter avatar (FR-USER-16): 1–2 initials on a tint picked from 8 trip colours by a stable hash of the
/// member id; placeholders get a dashed ring. No photos in 1.0.0.
public struct MemberAvatar: View {
    public enum Size: Sendable {
        case small, medium, large
        var points: CGFloat { switch self { case .small: 24; case .medium: 34; case .large: 56 } }
    }

    private let name: String
    private let seed: String
    private let size: Size
    private let isPlaceholder: Bool

    public init(name: String, seed: String, size: Size = .medium, isPlaceholder: Bool = false) {
        self.name = name
        self.seed = seed
        self.size = size
        self.isPlaceholder = isPlaceholder
    }

    public var body: some View {
        Text(initials)
            .font(.system(size: size.points * 0.4, weight: .bold))
            .foregroundStyle(AppColor.onSurface)
            .frame(width: size.points, height: size.points)
            .background(AppColor.trip(tint).opacity(0.22), in: Circle())
            .overlay {
                if isPlaceholder {
                    Circle().stroke(AppColor.onSurfaceMuted, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                }
            }
            .accessibilityHidden(true)
    }

    private var initials: String {
        let words = name.split(separator: " ").filter { !$0.isEmpty }
        let letters = words.prefix(size == .small ? 1 : 2).compactMap { $0.first.map(String.init) }
        return letters.joined().uppercased()
    }

    private static let palette: [TripTint] = [.red, .orange, .yellow, .green, .teal, .blue, .purple, .pink]

    /// FNV-1a over UTF-8: stable across launches (unlike `hashValue`).
    private var tint: TripTint {
        var hash: UInt32 = 2_166_136_261
        for byte in seed.utf8 { hash = (hash ^ UInt32(byte)) &* 16_777_619 }
        return Self.palette[Int(hash % UInt32(Self.palette.count))]
    }
}

/// Overlapping avatars with a 2pt surface ring (Wishlist voters).
public struct AvatarStack: View {
    private let people: [(name: String, seed: String)]

    public init(_ people: [(name: String, seed: String)]) { self.people = people }

    public var body: some View {
        HStack(spacing: -8) {
            ForEach(Array(people.enumerated()), id: \.offset) { _, person in
                MemberAvatar(name: person.name, seed: person.seed, size: .small)
                    .overlay(Circle().stroke(AppColor.surface, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 32pt teal-mist tile with an icon (settings rows, menus, sync items).
public struct IconTile: View {
    private let icon: String
    private let tint: Color

    public init(_ icon: String, tint: Color = AppColor.onPrimaryContainer) {
        self.icon = icon
        self.tint = tint
    }

    public var body: some View {
        Image(systemName: icon)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .background(AppColor.primaryContainer, in: RoundedRectangle(cornerRadius: Radius.icon))
            .accessibilityHidden(true)
    }
}

/// 40pt category thumb (expense rows, places, stats).
public struct CategoryThumb: View {
    private let symbol: String

    public init(symbol: String) { self.symbol = symbol }

    public var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(AppColor.onPrimaryContainer)
            .frame(width: 40, height: 40)
            .background(AppColor.primaryContainer, in: RoundedRectangle(cornerRadius: Radius.md))
            .accessibilityHidden(true)
    }
}

/// Trip icon on its trip-colour tint (trip cards, headers, calendar, sync groups).
public struct TripIconBadge: View {
    public enum Size: Sendable {
        case small, medium, large
        var points: CGFloat { switch self { case .small: 28; case .medium: 40; case .large: 56 } }
    }

    private let symbol: String
    private let tint: Color
    private let size: Size

    /// `tint`: the trip colour (`AppColor.trip`); the tile is 16 % of it over surface (`containerMix`).
    public init(symbol: String, tint: Color, size: Size = .medium) {
        self.symbol = symbol
        self.tint = tint
        self.size = size
    }

    public var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size.points * 0.45, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size.points, height: size.points)
            .background {
                RoundedRectangle(cornerRadius: Radius.md).fill(AppColor.surface)
                    .overlay(RoundedRectangle(cornerRadius: Radius.md).fill(tint.opacity(0.16)))
            }
            .accessibilityHidden(true)
    }
}

#Preview("Avatars & thumbs") {
    VStack(spacing: Spacing.md) {
        HStack {
            MemberAvatar(name: "Minh", seed: "m1", size: .small)
            MemberAvatar(name: "Thảo Nguyễn", seed: "m2")
            MemberAvatar(name: "Phúc", seed: "m3", isPlaceholder: true)
            MemberAvatar(name: "Lan", seed: "m4", size: .large)
            AvatarStack([("Lan", "a"), ("Minh", "b"), ("Phúc", "c")])
        }
        HStack {
            IconTile(Icon.language)
            CategoryThumb(symbol: "fork.knife")
            CategoryThumb(symbol: "bed.double")
            TripIconBadge(symbol: "airplane", tint: AppColor.trip(.blue))
            TripIconBadge(symbol: "beach.umbrella", tint: AppColor.trip(.orange), size: .large)
        }
    }
    .padding()
}
