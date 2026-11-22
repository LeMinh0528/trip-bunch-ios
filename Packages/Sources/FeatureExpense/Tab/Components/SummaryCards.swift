import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import ItineraryDomain
import SettlementDomain
import SwiftUI
import TripDomain

/// Tổng chi / Tổng đóng quỹ / Chi trung bình/người (FR-EXP-24).
struct SummaryCard: View {
    let trip: Trip
    let balances: TripBalances?
    let hasExpenses: Bool

    var body: some View {
        Card {
            KeyValueRow(tr("ext_total_spent"), money: Money(balances?.totalSpent ?? 0, trip.baseCurrency), isEmphasized: true)
            if hasExpenses {
                KeyValueRow(tr("ext_total_fund"), money: Money(balances?.totalFund ?? 0, trip.baseCurrency))
                KeyValueRow(tr("ext_avg_per_person"), money: Money(balances?.averagePerPerson ?? 0, trip.baseCurrency))
            }
        }
    }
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
                    Text(tr("ext_budget_card")).typeStyle(.bodyStrong).foregroundStyle(AppColor.onSurface)
                    Spacer()
                    Text(tr("ext_budget_lines", ["n": String(budget.lineCount)]))
                        .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                    Image(systemName: Icon.chevronRight).imageScale(.small).foregroundStyle(AppColor.onSurfaceMuted)
                }
                Text(tr("ext_budget_spent", [
                    "spent": MoneyFormat.string(Money(spent, base)), "planned": MoneyFormat.string(Money(budget.totalBase, base)),
                ]))
                .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                Meter(numerator: spent, denominator: budget.totalBase)
                if spent > budget.totalBase {
                    Text(tr("ext_budget_over", ["amount": MoneyFormat.string(Money(spent - budget.totalBase, base))]))
                        .typeStyle(.caption).foregroundStyle(AppColor.negative)
                }
                if !budget.missingFxCurrencies.isEmpty {
                    Text(tr("iti_budget_missing_fx", ["currencies": budget.missingFxCurrencies.map(\.rawValue).joined(separator: ", ")]))
                        .typeStyle(.caption).foregroundStyle(AppColor.onWarningContainer)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// "Bạn đang được nợ / Bạn đang nợ" (signature balance card).
struct MyBalanceCard: View {
    let balance: Int64
    let currency: CurrencyCode
    let action: () -> Void

    var body: some View {
        let caption = balance > 0 ? "ext_balance_owed_caption" : (balance < 0 ? "ext_balance_owe_caption" : "ext_balance_zero_caption")
        BalanceCard(caption: tr(caption), balance: Money(balance, currency), action: action)
    }
}
