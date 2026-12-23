import SwiftUI

/// Trip card (DESIGN "Thẻ chuyến đi", SCR-003/016/022/027): plain card (card colour, 16pt corners, 1pt outline-variant
/// border, no shadow), trip thumb, Title Card name with an optional trip status chip, icon meta line(s) (calendar = dates, pin = destination, shield/person = role, box + date =
/// archived; name in 14/500 as wireframe `.tripcard .b`), the favourite star pinned top-right (12pt) and up to 3 stacked 22pt avatars + "+n" bottom-right.
public struct TripCard<Accessory: View>: View {
    private let symbol: String
    private let tint: TripTint
    private let title: String
    private let status: TripStatusChip?
    private let meta: [[IconMetaLine.Item]]
    private let people: [(name: String, seed: String)]
    private let memberCount: Int?
    private let placeholders: Set<String>
    private let dayChip: String?
    private let accessory: Accessory

    /// `meta`: one `IconMetaLine` per inner array. `accessory`: the favourite star (top-right).
    /// `dayChip`: "Ngày n/N" pill of an ongoing trip.
    public init(
        symbol: String, tint: TripTint, title: String, status: TripStatusChip? = nil, meta: [[IconMetaLine.Item]],
        people: [(name: String, seed: String)] = [], memberCount: Int? = nil, placeholders: Set<String> = [],
        dayChip: String? = nil,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) {
        self.dayChip = dayChip
        self.memberCount = memberCount
        self.placeholders = placeholders
        self.symbol = symbol
        self.tint = tint
        self.title = title
        self.status = status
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
                    if let status { status }
                    if let dayChip {
                        Text(dayChip).typeFace(.labelMedium, size: 12, lineHeight: 16)
                            .foregroundStyle(AppColor.onPrimaryContainer)
                            .lineLimit(1)
                            .padding(.horizontal, Spacing.sm)
                            .frame(height: Tokens.Component.TripCard.dayChipHeight)
                            .background(AppColor.primaryContainer, in: Capsule())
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
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: Radius.card))
        .cardOutline()
        // `.tc-star` 12pt from the corner: the 44pt touch target centres the 20pt star there.
        .overlay(alignment: .topTrailing) { accessory }
        .overlay(alignment: .bottomTrailing) {
            if !people.isEmpty {
                AvatarStack(people, isSmall: true, total: memberCount, placeholders: placeholders).padding(Spacing.md)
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
            title: "Một chuyến đi có tên rất dài để kiểm tra xuống dòng của thẻ chuyến đi",
            status: TripStatusChip("Đang diễn ra", kind: .go),
            meta: [[.init(icon: Icon.archive, text: "03/2025"), .init(icon: Icon.user, text: "Thành viên")]]
        ) {
            FavoriteButton(isFavorite: false) {}
        }
    }
    .padding()
    .background(AppColor.contentTray)
}
