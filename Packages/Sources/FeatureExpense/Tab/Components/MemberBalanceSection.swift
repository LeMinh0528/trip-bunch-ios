import CoreModel
import CoreModelUI
import DesignSystem
import SettlementDomain
import SwiftUI
import TripDomain

/// "Từng người · Còn lại": one signed remaining per member; tap → SCR-014.
struct MemberBalanceSection: View {
    let balances: TripBalances
    let members: [TripMember]
    let onOpen: (MemberID) -> Void

    var body: some View {
        SectionHeader(tr("ext_section_members")) { Text(tr("ext_col_remaining")) }
        GroupedSection {
            ForEach(rows) { row in
                Button { onOpen(row.member.id) } label: {
                    MemberBalanceRow(member: row.member, balance: Money(row.balance, balances.baseCurrency))
                }
                .buttonStyle(.plain)
                if row.member.id != rows.last?.member.id { RowDivider() }
            }
        }
    }

    private var rows: [Row] {
        balances.members.compactMap { line in
            members.first { $0.id == line.memberId }.map { Row(member: $0, balance: line.balance) }
        }
    }

    private struct Row: Identifiable {
        let member: TripMember
        let balance: Int64
        var id: MemberID { member.id }
    }
}

private struct MemberBalanceRow: View {
    let member: TripMember
    let balance: Money

    var body: some View {
        HStack(spacing: Spacing.md) {
            MemberAvatar(name: member.displayName, seed: member.id.rawValue, isPlaceholder: member.isPlaceholder)
            HStack(spacing: Spacing.xs) {
                Text(member.displayName).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                if member.isMe { Text(tr("common_you_suffix")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
                if member.isPlaceholder { Tag(tr("mem_placeholder_label")) }
            }
            Spacer(minLength: Spacing.sm)
            MoneyText(balance, sign: .always, style: member.isMe ? .titleSmall : .bodyMedium)
            Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconChip)).foregroundStyle(AppColor.onSurfaceVariant)
        }
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
