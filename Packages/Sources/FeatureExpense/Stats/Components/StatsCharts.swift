import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// Total vs planned budget, by category (meters + %), by day (bar chart), by member — `kind = expense` only.
struct StatsCharts: View {
    let stats: ExpenseStats
    let timeZone: TimeZone

    var body: some View {
        let base = stats.baseCurrency
        Card {
            KeyValueRow(tr("ext_total_spent")) { MoneyText(Money(stats.totalSpent, base), style: .amountMedium) }
            Text(tr("sta_count", ["n": String(stats.memberCount), "m": String(stats.expenseCount)]))
                .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            if let budget = stats.estimatedBudget {
                KeyValueRow(tr("sta_estimated_budget"), money: Money(budget, base))
                Meter(numerator: stats.totalSpent, denominator: budget)
            }
        }
        SectionHeader(tr("sta_by_category"))
        Card {
            ForEach(stats.byCategory) { line in
                HStack(spacing: Spacing.md) {
                    CategoryThumb(line.category)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        HStack {
                            Text(line.category.label).typeStyle(.body)
                            Spacer()
                            Text(tr("sta_percent", [
                                "amount": MoneyFormat.string(Money(line.amountBase, base)),
                                "percent": String(percent(line.amountBase)),
                            ]))
                            .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                        }
                        Meter(numerator: line.amountBase, denominator: stats.totalSpent)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        SectionHeader(tr("sta_by_day"))
        Card {
            BarChart(bars: stats.byDay.enumerated().map { index, day in
                BarChart.Bar(
                    id: index, value: day.amountBase, axisLabel: DateText.dayMonth(day.date),
                    valueLabel: tr("common_dot_join", [
                        "a": DateText.dayMonth(day.date), "b": MoneyFormat.string(Money(day.amountBase, base)),
                    ])
                )
            })
        }
        SectionHeader(tr("sta_by_member"))
        Card {
            ForEach(stats.byMember) { line in
                KeyValueRow(line.displayName, money: Money(line.amountBase, base))
            }
        }
    }

    /// Whole percent, integer math.
    private func percent(_ amount: Int64) -> Int64 {
        stats.totalSpent > 0 ? amount * 100 / stats.totalSpent : 0
    }
}

/// "Xuất báo cáo": PDF (online, async job) and CSV (local, works offline).
struct ExportSection: View {
    let state: ExpenseStatsUiState
    let onIntent: (ExpenseStatsIntent) -> Void

    var body: some View {
        SectionHeader(tr("sta_export_section"))
        HStack(spacing: Spacing.sm) {
            switch state.pdf {
            case .idle:
                SecondaryButton(tr("sta_export_pdf"), icon: Icon.download) { onIntent(.exportPdf) }
                    .disabled(!state.isOnline)
            case .generating:
                PrimaryButton(tr("sta_pdf_generating"), isLoading: true) {}
            case .ready:
                PrimaryButton(tr("prf_export_download"), icon: Icon.download) { onIntent(.openPdf) }
            }
            if let csv = state.csv {
                ShareLink(item: csv, preview: SharePreview(csv.fileName)) {
                    Label(tr("sta_export_csv"), systemImage: Icon.spreadsheet)
                        .typeStyle(.bodyStrong)
                        .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
                        .foregroundStyle(AppColor.onSurface)
                        .background(AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.md))
                        .overlay(RoundedRectangle(cornerRadius: Radius.md).stroke(AppColor.outline, lineWidth: 1))
                }
            }
        }
        if case .ready = state.pdf { Text(tr("sta_pdf_ready")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
        if !state.isOnline { OfflineNote(tr("sta_pdf_need_network")) }
    }
}
