import SwiftUI

/// Letter avatar (FR-USER-16, DESIGN "Avatar"): 1–2 initials (500) on the person's identity hue, fixed per person
/// by a stable hash of the member id; placeholders get a dashed ring. No photos in 1.0.0.
public struct MemberAvatar: View {
    public enum Size: Sendable {
        /// 22pt trip-card stack, 24pt inline, 28pt pending-requests stack, 32pt avatar stack, 40pt rows, 56pt headers,
        /// 88pt "Sửa hồ sơ".
        case stackSmall, small, stackMedium, stack, medium, large, hero
        var points: CGFloat {
            switch self {
            case .stackSmall: 22
            case .small: 24
            case .stackMedium: 28
            case .stack: 32
            case .medium: 40
            case .large: 56
            case .hero: 88
            }
        }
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
        let hue = Hue.forSeed(seed)
        Text(initials)
            .font(TypeStyle.labelLarge.font(size: size.points * 0.42))
            .foregroundStyle(hue.on)
            .frame(width: size.points, height: size.points)
            .background(hue.container, in: Circle())
            .overlay {
                // Hero avatar: 4pt white ring (wireframe `.profile-hero .av`).
                if size == .hero { Circle().stroke(AppColor.card, lineWidth: 4) }
                if isPlaceholder {
                    Circle().strokeBorder(AppColor.onSurfaceVariant, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                }
            }
            .accessibilityHidden(true)
    }

    private var initials: String {
        let words = name.split(separator: " ").filter { !$0.isEmpty }
        let count = size.points < 32 ? 1 : 2
        let letters = words.prefix(count).compactMap { $0.first.map(String.init) }
        return letters.joined().uppercased()
    }
}

extension Hue {
    /// FNV-1a over UTF-8: stable across launches (unlike `hashValue`), so a person keeps their hue.
    public static func forSeed(_ seed: String) -> Hue {
        var hash: UInt32 = 2_166_136_261
        for byte in seed.utf8 { hash = (hash ^ UInt32(byte)) &* 16_777_619 }
        return allCases[Int(hash % UInt32(allCases.count))]
    }
}

/// Overlapping avatars (DESIGN "avatar-stack"): 32pt (22pt `isSmall`), 8pt overlap, 2pt ring of the surface they sit
/// on, at most `limit` faces then a primary "+n" tile (600).
public struct AvatarStack: View {
    private let people: [(name: String, seed: String)]
    private let limit: Int
    private let isSmall: Bool
    private let ring: Color
    private let total: Int?
    private let placeholders: Set<String>

    /// `total`: real head count when `people` is only a preview ("+n" = total − shown). `placeholders`: seeds drawn
    /// with the dashed placeholder ring.
    public init(
        _ people: [(name: String, seed: String)], limit: Int = 3, isSmall: Bool = false,
        ring: Color = AppColor.card, total: Int? = nil, placeholders: Set<String> = []
    ) {
        self.people = people
        self.limit = limit
        self.isSmall = isSmall
        self.ring = ring
        self.total = total
        self.placeholders = placeholders
    }

    public var body: some View {
        let size: MemberAvatar.Size = isSmall ? .stackSmall : .stack
        let shown = people.prefix(limit)
        let extra = max(total ?? people.count, people.count) - shown.count
        HStack(spacing: isSmall ? -6 : -8) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, person in
                MemberAvatar(name: person.name, seed: person.seed, size: size, isPlaceholder: placeholders.contains(person.seed))
                    .overlay(Circle().stroke(ring, lineWidth: 2))
            }
            if extra > 0 {
                Text(verbatim: "+\(extra)")
                    .font(TypeStyle.titleCard.font(size: size.points * 0.4))
                    .foregroundStyle(AppColor.onPrimary)
                    .frame(width: size.points, height: size.points)
                    .background(AppColor.primary, in: Circle())
                    .overlay(Circle().stroke(ring, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 40pt round icon container (DESIGN "icon-container"): secondary-container with an on-secondary-container icon.
/// `tint` overrides the icon colour (danger rows); `isWarning` is the warning variant.
public struct IconTile: View {
    private let icon: String
    private let tint: Color
    private let isWarning: Bool

    public init(_ icon: String, tint: Color = AppColor.onSecondaryContainer, isWarning: Bool = false) {
        self.icon = icon
        self.tint = tint
        self.isWarning = isWarning
    }

    public var body: some View {
        Image(systemName: icon)
            .font(.system(size: ComponentSize.iconSmall))
            .foregroundStyle(isWarning ? AppColor.warning : tint)
            .frame(width: 40, height: 40)
            .background(isWarning ? AppColor.warningContainer : AppColor.secondaryContainer, in: Circle())
            .accessibilityHidden(true)
    }
}

/// 40pt thumb, 12pt corners (DESIGN "thumb"): the category's identity hue (container + on-hue icon); teal by default.
public struct CategoryThumb: View {
    private let symbol: String
    private let hue: Hue
    private let size: CGFloat

    public init(symbol: String, hue: Hue = .teal, size: CGFloat = 40) {
        self.symbol = symbol
        self.hue = hue
        self.size = size
    }

    public var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5))
            .foregroundStyle(hue.on)
            .frame(width: size, height: size)
            .background(hue.container, in: RoundedRectangle(cornerRadius: Radius.md))
            .accessibilityHidden(true)
    }
}

/// Trip icon (DESIGN "Biểu tượng chuyến đi"): the filled SF Symbol of `trip-icons.json` on its trip-colour tile —
/// tile = trip colour 16 % over white (dark 26 % over the card), glyph = 72 % trip colour + 28 % black (dark 62 % +
/// 38 % white). Tile, corner and glyph sizes per place from `assets.tripIcons.sizes`; the icon keeps its size at
/// large text sizes.
public struct TripIconBadge: View {
    public enum Size: Sendable {
        /// Form tile (30, radius 10, glyph 18): invite sheet header, form quick row.
        case small
        /// "Theo chuyến đi" rows (36 / 12 / 20).
        case row
        /// List thumb (40 / 12 / 22).
        case medium
        /// Trip detail hero (48 / 12 / 26; design-01 `.bar .hero .thumb` radius 12 = `shape.custom.tripIcon`).
        case hero
        /// Icon picker (40 / 12 / 24).
        case picker

        var metrics: (size: CGFloat, radius: CGFloat, glyph: CGFloat) {
            typealias S = Tokens.TripIcon.Sizes
            return switch self {
            case .small: (S.FormTile.height, S.FormTile.radius, S.FormTile.glyph)
            case .row: (S.TripStat.size, S.TripStat.radius, S.TripStat.glyph)
            case .medium: (S.Thumb.size, S.Thumb.radius, S.Thumb.glyph)
            case .hero: (S.Hero.size, Tokens.Shape.Custom.tripIcon, S.Hero.glyph)
            case .picker: (S.Picker.size, S.Picker.radius, S.Picker.glyph)
            }
        }
    }

    private let symbol: String
    private let tint: TripTint
    private let size: Size

    /// `symbol`: SF Symbol of the trip icon key (`Tokens.tripIconSymbols`); `tint`: the trip colour.
    public init(symbol: String, tint: TripTint, size: Size = .medium) {
        self.symbol = symbol
        self.tint = tint
        self.size = size
    }

    public var body: some View {
        let metrics = size.metrics
        Image(systemName: symbol)
            .font(.system(size: metrics.glyph))
            .foregroundStyle(AppColor.tripGlyph(tint))
            .frame(width: metrics.size, height: metrics.size)
            .background(AppColor.tripContainer(tint), in: RoundedRectangle(cornerRadius: metrics.radius))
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
        }
        HStack {
            AvatarStack([("Lan", "a"), ("Minh", "b"), ("Phúc", "c"), ("Hà", "d"), ("Tú", "e")])
            AvatarStack([("Lan", "a"), ("Minh", "b")], isSmall: true)
        }
        HStack {
            IconTile(Icon.language)
            IconTile(Icon.warning, isWarning: true)
            CategoryThumb(symbol: "fork.knife", hue: .coral)
            CategoryThumb(symbol: "bed.double", hue: .violet)
            TripIconBadge(symbol: "airplane", tint: .blue)
            TripIconBadge(symbol: "beach.umbrella.fill", tint: .orange, size: .hero)
        }
    }
    .padding()
    .background(AppColor.contentTray)
}
