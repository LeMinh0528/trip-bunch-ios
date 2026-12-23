import SwiftUI

/// Expense list row (SCR-010 "Mọi khoản chi", E5): category thumb, title + unsigned amount, meta line,
/// optional "Bạn: +x / −y" line and tags (transfer, sync). `symbol`: category icon (ignored for a transfer),
/// `hue`: the category's identity hue; `amount`: the unsigned total, already formatted. Rejected rows (E5) are
/// tinted error-container 40 % across the whole card width.
public struct ExpenseRow<Tags: View>: View {
    private let symbol: String
    private let hue: Hue
    private let isTransfer: Bool
    private let title: String
    private let amount: String
    private let meta: String
    private let myDelta: String?
    private let isRejected: Bool
    private let tags: Tags
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(
        symbol: String, hue: Hue = .teal, isTransfer: Bool, title: String, amount: String, meta: String, myDelta: String? = nil,
        isRejected: Bool = false, @ViewBuilder tags: () -> Tags = { EmptyView() }
    ) {
        self.symbol = symbol
        self.hue = hue
        self.isTransfer = isTransfer
        self.title = title
        self.amount = amount
        self.meta = meta
        self.myDelta = myDelta
        self.isRejected = isRejected
        self.tags = tags()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            if isTransfer {
                CategoryThumb(symbol: Icon.transfer, hue: .teal)
            } else {
                CategoryThumb(symbol: symbol, hue: hue)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    // Name: 1 line, 2 at accessibility text sizes (11-adapt), full name still read by VoiceOver.
                    Text(title).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    Spacer(minLength: Spacing.sm)
                    MoneyText(amount, style: .titleSmall)
                }
                Text(meta).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                if let myDelta { Text(myDelta).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
                HStack(spacing: Spacing.xs) { tags }
            }
        }
        .padding(.vertical, Spacing.sm)
        .background {
            // E5: the tint runs across the whole card width (the group pads rows by 16).
            if isRejected { AppColor.rejectedRow.padding(.horizontal, -Spacing.lg) }
        }
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview("Expense rows") {
    GroupedSection {
        ExpenseRow(symbol: "fork.knife", hue: .coral, isTransfer: false, title: "Ăn tối hải sản", amount: "800.000đ",
                   meta: "Đồ ăn · Minh trả", myDelta: "Bạn: +800.000đ / −266.667đ")
        RowDivider()
        ExpenseRow(symbol: "", isTransfer: true, title: "Góp quỹ", amount: "500.000đ", meta: "Lan → Minh") {
            Tag("Chuyển tiền")
            SyncBadge(state: .pending)
        }
        RowDivider()
        ExpenseRow(symbol: "fork.knife", isTransfer: false, title: "Chợ đêm", amount: "320.000đ",
                   meta: "Đồ ăn · Minh trả", isRejected: true) {
            SyncBadge(state: .rejected)
            Text("Chuyến đi đã chốt sổ").typeStyle(.bodySmall)
        }
    }
    .padding()
    .background(AppColor.contentTray)
}
