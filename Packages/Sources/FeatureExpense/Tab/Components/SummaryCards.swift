import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import ItineraryDomain
import SettlementDomain
import SwiftUI
import TripDomain

/// Tổng chi / Tổng đóng quỹ / Chi trung bình/người (FR-EXP-24): the design-01 3-column totals card; before the first
/// expense only Tổng chi, as one row.
struct SummaryCard: View {
    let trip: Trip
    let balances: TripBalances?
    let hasExpenses: Bool

    var body: some View {
        if hasExpenses {
            TotalsCard([
                (tr("ext_total_spent"), money(balances?.totalSpent)),
                (tr("ext_total_fund"), money(balances?.totalFund)),
                (tr("ext_avg_per_person"), money(balances?.averagePerPerson)),
            ])
        } else {
            Card {
                HStack {
                    Text(tr("ext_total_spent"))
                    Spacer(minLength: Spacing.sm)
                    Text(money(balances?.totalSpent)).fontWeight(.medium)
                }
                .typeStyle(.bodySmall)
                .foregroundStyle(AppColor.onSurfaceVariant)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func money(_ amount: Int64?) -> String { MoneyFormat.string(Money(amount ?? 0, trip.baseCurrency)) }
}

/// "Ngân sách dự kiến · n khoản ›" with spent vs planned meter (FR-MAP-23).
struct PlannedBudgetCard: View {
    let budget: PlannedBudget
    let spent: Int64
    let action: () -> Void

    var body: some View {
        let base = budget.baseCurrency
        Button(action: action) {
            Card {
                HStack {
                    Text(tr("ext_budget_card")).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                    Spacer()
                    Text(tr("ext_budget_lines", ["n": String(budget.lineCount)]))
                        .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconMeta)).foregroundStyle(AppColor.onSurfaceVariant)
                }
                spentLine(spent: MoneyFormat.string(Money(spent, base)), planned: MoneyFormat.string(Money(budget.totalBase, base)))
                Meter(numerator: spent, denominator: budget.totalBase)
                if let over = budget.overBy(spent: spent) {
                    Text(tr("ext_budget_over", ["amount": MoneyFormat.string(Money(over, base))]))
                        .typeStyle(.bodySmall).foregroundStyle(AppColor.warning)
                }
                if !budget.missingFxCurrencies.isEmpty {
                    Text(tr("iti_budget_missing_fx", ["currencies": budget.missingFxCurrencies.map(\.rawValue).joined(separator: ", ")]))
                        .typeStyle(.bodySmall).foregroundStyle(AppColor.onWarningContainer)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    /// "Đã chi **6.400.000đ** / 4.200.000đ" — the spent amount 500 on-surface (wireframe SCR-010).
    private func spentLine(spent: String, planned: String) -> some View {
        let marker = "\u{1}"
        let parts = tr("ext_budget_spent", ["spent": marker, "planned": planned]).components(separatedBy: marker)
        return (Text(parts.first ?? "")
            + Text(spent).fontWeight(.medium).foregroundColor(AppColor.onSurface)
            + Text(parts.dropFirst().joined()))
            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
    }
}

/// "Bạn đang được nợ / Bạn đang nợ" (signature balance card).
struct MyBalanceCard: View {
    let balance: Int64
    let currency: CurrencyCode
    let action: () -> Void

    var body: some View {
        let caption = balance > 0 ? "ext_balance_owed_caption" : (balance < 0 ? "ext_balance_owe_caption" : "ext_balance_zero_caption")
        BalanceCard(caption: tr(caption), balance: Money(balance, currency), hint: tr("ext_my_balance_hint"), action: action)
    }
}
