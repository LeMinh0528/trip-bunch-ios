import SwiftUI

/// Trip card (DESIGN "Thẻ chuyến đi", SCR-003/016/022/027): white card, trip thumb, Title Card name with an optional
/// compact status tag, icon meta line(s) (calendar = dates, pin = destination, shield/person = role, box + date =
/// archived; name in 14/500 as wireframe `.tripcard .b`), the favourite star pinned top-right (12pt) and up to 3 stacked 22pt avatars + "+n" bottom-right.
public struct TripCard<Accessory: View>: View {
    private let symbol: String
    private let tint: TripTint
    private let title: String
    private let statusTag: String?
    private let meta: [[IconMetaLine.Item]]
    private let people: [(name: String, seed: String)]
    private let memberCount: Int?
    private let placeholders: Set<String>
    private let isOngoing: Bool
    private let dayChip: String?
    private let accessory: Accessory

    /// `meta`: one `IconMetaLine` per inner array. `accessory`: the favourite star (top-right).
    /// `isOngoing`: card of the "Đang diễn ra" section (warm gradient + contour lines); `dayChip`: "Ngày n/N" pill.
    public init(
        symbol: String, tint: TripTint, title: String, statusTag: String? = nil, meta: [[IconMetaLine.Item]],
        people: [(name: String, seed: String)] = [], memberCount: Int? = nil, placeholders: Set<String> = [],
        isOngoing: Bool = false, dayChip: String? = nil,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) {
        self.isOngoing = isOngoing
        self.dayChip = dayChip
        self.memberCount = memberCount
        self.placeholders = placeholders
        self.symbol = symbol
        self.tint = tint
        self.title = title
        self.statusTag = statusTag
        self.meta = meta
        self.people = people
        self.accessory = accessory()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            TripIconBadge(symbol: symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                    Text(title).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface).lineLimit(2)
                    if let statusTag { Tag(statusTag, isCompact: true) }
                    if let dayChip {
                        Text(dayChip).typeFace(.labelMedium, size: 12, lineHeight: 16)
                            .foregroundStyle(AppColor.onSecondaryContainer)
                            .lineLimit(1)
                            .padding(.horizontal, Spacing.sm)
                            .frame(height: Tokens.Component.TripCard.dayChipHeight)
                            .background(AppColor.secondaryContainer, in: Capsule())
                    }
                }
                .padding(.trailing, 26)
                ForEach(Array(meta.enumerated()), id: \.offset) { index, items in
                    IconMetaLine(items).padding(.trailing, index == meta.count - 1 && !people.isEmpty ? 64 : 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            // The avatar stack (bottom-right, hidden) is read once as "{n} thành viên".
            .accessibilityValue(people.isEmpty ? "" : tr("trl_members_a11y", ["n": String(memberCount ?? people.count)]))
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { background }
        // `.tc-star` 12pt from the corner: the 44pt touch target centres the 20pt star there.
        .overlay(alignment: .topTrailing) { accessory }
        .overlay(alignment: .bottomTrailing) {
            if !people.isEmpty {
                AvatarStack(people, isSmall: true, total: memberCount, placeholders: placeholders).padding(Spacing.md)
            }
        }
        .panelShadow()
    }

    /// `component.tripCard.ongoing*`: card colour to 42 % of the width, then warm to the right edge (≈100°), with
    /// the contour lines (`card-topo`, 200×120) hanging off the bottom-right corner.
    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md)
        return Group {
            if isOngoing {
                LinearGradient(
                    stops: [.init(color: AppColor.card, location: 0), .init(color: AppColor.card, location: 0.42),
                            .init(color: AppColor.dynamic(0xFFF4D8, 0x313733), location: 1)],
                    startPoint: UnitPoint(x: 0, y: 0.41), endPoint: UnitPoint(x: 1, y: 0.59)
                )
                .overlay(alignment: .bottomTrailing) {
                    Image("card-topo", bundle: .module).resizable()
                        .frame(width: 200, height: 120).offset(x: 8, y: 10)
                        .accessibilityHidden(true)
                }
                .clipShape(shape)
            } else {
                shape.fill(AppColor.card)
            }
        }
    }
}

/// Star toggle for a trip favourite (FR-TRIP-18): 20pt on-surface-variant; filled yellow when on.
public struct FavoriteButton: View {
    private let isFavorite: Bool
    private let tint: Color
    private let action: () -> Void

    public init(isFavorite: Bool, tint: Color = AppColor.onSurfaceVariant, action: @escaping () -> Void) {
        self.isFavorite = isFavorite
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: isFavorite ? Icon.starFilled : Icon.star)
                .font(.system(size: ComponentSize.iconSmall))
                .foregroundStyle(isFavorite ? AppColor.favorite : tint)
                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr(isFavorite ? "trl_favorite_remove" : "trl_favorite_add"))
    }
}

#Preview("Trip card") {
    VStack(spacing: Spacing.sm) {
        TripCard(
            symbol: "airplane", tint: .blue, title: "Đà Lạt cuối tuần",
            meta: [[.init(icon: Icon.calendar, text: "12/12 – 14/12"), .init(icon: Icon.pin, text: "Đà Lạt")],
                   [.init(icon: Icon.shield, text: "Trưởng nhóm")]],
            people: [("Lan", "a"), ("Minh", "b"), ("Phúc", "c"), ("Hà", "d"), ("Tú", "e")]
        ) {
            FavoriteButton(isFavorite: true) {}
        }
        TripCard(
            symbol: "mountain.2", tint: .green,
            title: "Một chuyến đi có tên rất dài để kiểm tra xuống dòng của thẻ chuyến đi", statusTag: "Đang đi",
            meta: [[.init(icon: Icon.archive, text: "03/2025"), .init(icon: Icon.user, text: "Thành viên")]]
        ) {
            FavoriteButton(isFavorite: false) {}
        }
    }
    .padding()
    .background(AppColor.contentTray)
}
