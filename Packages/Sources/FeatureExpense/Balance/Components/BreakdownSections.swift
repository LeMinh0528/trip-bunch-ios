import CoreModel
import CoreModelUI
import DesignSystem
import SettlementDomain
import SwiftUI
import TripDomain

/// Đã trả · Phải đóng · Đã chuyển/nhận tất toán · Còn lại.
struct BreakdownTotals: View {
    let content: BalanceBreakdownUiState.Content

    var body: some View {
        let currency = content.currency
        GroupedSection {
            KeyValueRow(tr("ext_col_paid"), money: Money(content.paid, currency)).frame(minHeight: TouchTarget.row)
            RowDivider()
            KeyValueRow(tr("ext_col_share"), money: Money(content.share, currency)).frame(minHeight: TouchTarget.row)
            RowDivider()
            KeyValueRow(tr("ext_col_settled"), money: Money(content.settledNet, currency), sign: .always).frame(minHeight: TouchTarget.row)
            RowDivider()
            KeyValueRow(tr("ext_col_remaining"), money: Money(content.balance, currency), sign: .always, isEmphasized: true).frame(minHeight: TouchTarget.row)
        }
    }
}

/// Every expense touching the member (newest first), paid settlements, then the total (= header balance).
struct BreakdownList: View {
    let content: BalanceBreakdownUiState.Content
    let memberId: MemberID
    let members: [TripMember]
    let timeZone: TimeZone
    let onOpen: (ExpenseID) -> Void

    var body: some View {
        let currency = content.currency
        GroupedSection {
            ForEach(content.items) { item in
                Button { onOpen(item.expenseId) } label: { ItemRow(item: item, currency: currency, timeZone: timeZone) }
                    .buttonStyle(.plain)
                RowDivider()
            }
            ForEach(content.settlements) { settlement in
                SettlementRow(settlement: settlement, member: memberId, members: members, currency: currency,
                              timeZone: timeZone)
                RowDivider()
            }
            KeyValueRow(tr("bal_total"), money: Money(content.balance, currency), sign: .always, isEmphasized: true).frame(minHeight: TouchTarget.row)
        }
    }
}

private struct ItemRow: View {
    let item: BalanceBreakdownUiState.Line
    let currency: CurrencyCode
    let timeZone: TimeZone

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            if item.kind == .transfer { CategoryThumb(symbol: Icon.transfer) } else { CategoryThumb(item.category ?? .other) }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface).lineLimit(2)
                Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
            Spacer(minLength: Spacing.sm)
            VStack(alignment: .trailing, spacing: 2) {
                if item.paidBase != 0 && item.shareBase != 0 {
                    MoneyText(Money(item.paidBase, currency), sign: .always, style: .labelLarge)
                    MoneyText(Money(-item.shareBase, currency), sign: .always, style: .labelLarge)
                } else {
                    MoneyText(Money(item.net, currency), sign: .always, style: .labelLarge)
                }
            }
        }
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        let date = DateText.dayMonth(LocalDate(item.spentAt, in: timeZone))
        guard item.paidBase != 0, let payer = item.payerName else { return date }
        return tr("common_dot_join", ["a": date, "b": tr("ext_row_paid_by", ["name": payer])])
    }
}

private struct SettlementRow: View {
    let settlement: Settlement
    let member: MemberID
    let members: [TripMember]
    let currency: CurrencyCode
    let timeZone: TimeZone

    var body: some View {
        let sent = settlement.from == member
        HStack(spacing: Spacing.md) {
            IconTile(sent ? Icon.arrowUpRight : Icon.arrowDownLeft)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr(sent ? "bal_settlement_sent" : "bal_settlement_received", [
                    "name": ExpenseText.name(sent ? settlement.to : settlement.from, in: members),
                ]))
                .typeStyle(.bodyMedium)
                if let paidAt = settlement.paidAt {
                    Text(DateText.dayMonth(LocalDate(paidAt, in: timeZone))).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
            }
            Spacer()
            // Sending money raises the sender's balance (Data Contracts §6.4.1).
            MoneyText(Money(sent ? settlement.amount : -settlement.amount, currency), sign: .always, style: .labelLarge)
        }
        .frame(minHeight: TouchTarget.row)
        .accessibilityElement(children: .combine)
    }
}
