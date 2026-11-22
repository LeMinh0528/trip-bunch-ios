import SwiftUI

/// Expense list row (SCR-010 "Mọi khoản chi", E5): category thumb, title + unsigned amount, meta line,
/// optional "Bạn: +x / −y" line and tags (transfer, sync). `symbol`: category icon (ignored for a transfer);
/// `amount`: the unsigned total, already formatted.
public struct ExpenseRow<Tags: View>: View {
    private let symbol: String
    private let isTransfer: Bool
    private let title: String
    private let amount: String
    private let meta: String
    private let myDelta: String?
    private let isRejected: Bool
    private let tags: Tags

    public init(
        symbol: String, isTransfer: Bool, title: String, amount: String, meta: String, myDelta: String? = nil,
        isRejected: Bool = false, @ViewBuilder tags: () -> Tags = { EmptyView() }
    ) {
        self.symbol = symbol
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
                IconTile(Icon.transfer).frame(width: 40, height: 40)
            } else {
                CategoryThumb(symbol: symbol)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).typeStyle(.body).foregroundStyle(AppColor.onSurface).lineLimit(1)
                    Spacer(minLength: Spacing.sm)
                    MoneyText(amount, style: .bodyStrong)
                }
                Text(meta).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted).lineLimit(1)
                if let myDelta { Text(myDelta).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
                HStack(spacing: Spacing.xs) { tags }
            }
        }
        .padding(.vertical, Spacing.sm)
        .padding(.horizontal, isRejected ? Spacing.sm : 0)
        .background(isRejected ? AppColor.negativeContainer : Color.clear, in: RoundedRectangle(cornerRadius: Radius.md))
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview("Expense rows") {
    GroupedSection {
        ExpenseRow(symbol: "fork.knife", isTransfer: false, title: "Ăn tối hải sản", amount: "800.000đ",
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
            Text("Trip đã chốt sổ").typeStyle(.caption)
        }
    }
    .padding()
    .background(AppColor.background)
}
