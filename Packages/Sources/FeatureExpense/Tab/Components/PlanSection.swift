import CoreModel
import CoreModelUI
import DesignSystem
import SettlementDomain
import SwiftUI

/// "Cách chia": provisional (tag, no actions) or official with Mark complete / unmark (online only).
struct PlanSection: View {
    let state: ExpenseTabUiState
    let balances: TripBalances
    let onIntent: (ExpenseTabIntent) -> Void

    var body: some View {
        if !balances.plan.isEmpty {
            SectionHeader(tr("ext_plan_title")) {
                if balances.planMode == .provisional { Tag(tr("ext_plan_provisional"), style: .warning) }
            }
            GroupedSection {
                ForEach(balances.plan) { row in
                    PlanRowView(
                        from: ExpenseText.name(row.settlement.from, in: state.members),
                        to: ExpenseText.name(row.settlement.to, in: state.members),
                        amount: Money(row.settlement.amount, balances.baseCurrency),
                        status: status(row),
                        isBusy: state.busyRows.contains(row.id),
                        isOnline: state.isOnline,
                        onMark: { onIntent(.markPaid(row)) },
                        onUnmark: { onIntent(.unmarkPaid(row)) }
                    )
                    if row.id != balances.plan.last?.id { RowDivider() }
                }
            }
            if balances.planMode == .official && !state.isOnline { OfflineNote(tr("ext_need_network")) }
        }
    }

    private func status(_ row: PlanRow) -> PlanRowView.Status {
        switch balances.planMode {
        case .provisional: return .none
        case .readOnly: return row.isPaid ? .paid : .pending
        case .official:
            guard state.canMark(row) else { return row.isPaid ? .paid : .pending }
            return row.isPaid ? .paidUndoable : .markable
        }
    }
}

private struct PlanRowView: View {
    enum Status { case none, pending, paid, markable, paidUndoable }

    let from: String
    let to: String
    let amount: Money
    let status: Status
    let isBusy: Bool
    let isOnline: Bool
    let onMark: () -> Void
    let onUnmark: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            FromToLabel(from: from, to: to).typeStyle(.body).frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: Spacing.xs) {
                MoneyText(amount, style: .bodyStrong)
                trailing
            }
        }
        .frame(minHeight: TouchTarget.row)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("ext_plan_row_a11y", [
            "from": from, "to": to, "amount": MoneyFormat.string(amount),
            "status": tr(status == .paid || status == .paidUndoable ? "ext_plan_status_paid" : "ext_plan_status_pending"),
        ]))
    }

    @ViewBuilder private var trailing: some View {
        if isBusy {
            ProgressView()
        } else {
            switch status {
            case .none: EmptyView()
            case .pending: Tag(tr("ext_plan_status_pending"), style: .warning)
            case .paid: Tag(tr("ext_plan_status_paid"), icon: Icon.check, style: .success)
            case .markable: SmallButton(tr("ext_mark_complete"), kind: .primary, action: onMark).disabled(!isOnline)
            case .paidUndoable:
                HStack(spacing: Spacing.xs) {
                    Tag(tr("ext_plan_status_paid"), icon: Icon.check, style: .success)
                    SmallButton(tr("ext_unmark"), kind: .secondary, action: onUnmark).disabled(!isOnline)
                }
            }
        }
    }
}
