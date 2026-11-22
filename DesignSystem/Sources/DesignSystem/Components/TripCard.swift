import SwiftUI

/// Trip row/card (SCR-003, 016, 022, 027): icon on trip tint, title, metadata lines, optional tag and star.
public struct TripCard<Accessory: View>: View {
    private let symbol: String
    private let tint: Color
    private let title: String
    private let lines: [String]
    private let accessory: Accessory

    public init(
        symbol: String, tint: Color, title: String, lines: [String],
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) {
        self.symbol = symbol
        self.tint = tint
        self.title = title
        self.lines = lines
        self.accessory = accessory()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            TripIconBadge(symbol: symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).typeStyle(.bodyStrong).foregroundStyle(AppColor.onSurface).lineLimit(2)
                ForEach(lines, id: \.self) { line in
                    Text(line).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            accessory
        }
        .padding(14)
        .background(AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.lg))
        .panelShadow()
    }
}

/// Star toggle for a trip favourite (FR-TRIP-18).
public struct FavoriteButton: View {
    private let isFavorite: Bool
    private let tint: Color
    private let action: () -> Void

    public init(isFavorite: Bool, tint: Color = AppColor.onSurfaceMuted, action: @escaping () -> Void) {
        self.isFavorite = isFavorite
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: isFavorite ? Icon.starFilled : Icon.star)
                .foregroundStyle(isFavorite ? AppColor.warning : tint)
                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr(isFavorite ? "trl_favorite_remove" : "trl_favorite_add"))
    }
}

#Preview("Trip card") {
    VStack {
        TripCard(symbol: "airplane", tint: AppColor.trip(.blue), title: "Đà Lạt cuối tuần", lines: ["12/12 – 14/12 · Đà Lạt", "Owner"]) {
            FavoriteButton(isFavorite: true) {}
        }
        TripCard(symbol: "mountain.2", tint: AppColor.trip(.green), title: "Một chuyến đi có tên rất dài để kiểm tra xuống dòng của thẻ trip",
                 lines: ["03/2025 · Sapa", "Participant"]) {
            Tag("Đã lưu trữ", icon: Icon.archive)
        }
    }
    .padding()
    .background(AppColor.background)
}
