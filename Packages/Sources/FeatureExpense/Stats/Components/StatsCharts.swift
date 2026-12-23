import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// Total vs planned budget, by category (meters + %), by day (bar chart), by member — `kind = expense` only.
struct StatsCharts: View {
    let stats: ExpenseStats
    /// "Theo ngày": one bar per trip day (0đ days included), widened to any expense outside them, and the average.
    let daily: DailySpending

    var body: some View {
        // wireframe SCR-013 (Round 27): total card, then three blocks, each a header outside + one card (as SCR-026).
        let base = stats.baseCurrency
        Card {
            HStack(alignment: .center) {
                Text(tr("ext_total_spent")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                Spacer(minLength: Spacing.sm)
                MoneyText(Money(stats.totalSpent, base), style: .displaySmall)
            }
            Text(tr("sta_count", ["n": String(stats.memberCount), "m": String(stats.expenseCount)]))
                .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            if let budget = stats.estimatedBudget {
                Text(tr("sta_estimated_budget", ["amount": MoneyFormat.string(Money(budget, base))]))
                    .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                Meter(numerator: stats.totalSpent, denominator: budget)
            }
        }
        SectionHeader(tr("sta_by_category"))
        Card {
            VStack(spacing: Spacing.md) {
                ForEach(stats.byCategory) { line in
                    VStack(spacing: 6) {  // `.card.sect .srow` gap 6
                        HStack {
                            Text(line.category.label).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                            Spacer(minLength: Spacing.sm)
                            Text(tr("sta_percent", [
                                "amount": MoneyFormat.string(Money(line.amountBase, base)),
                                "percent": String(stats.percent(of: line.amountBase)),
                            ]))
                            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        }
                        Meter(numerator: line.amountBase, denominator: stats.totalSpent)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        SectionHeader(tr("sta_by_day"))
        Card {
            VStack(alignment: .leading, spacing: Spacing.md) {
                let days = daily.days
                BarChart(bars: days.enumerated().map { index, day in
                    let date = DateText.dayMonth(day.date)
                    let amount = MoneyFormat.string(Money(day.amountBase, base))
                    let dayNumber = ["n": String(index + 1), "date": date, "amount": amount]
                    return BarChart.Bar(
                        id: index, value: day.amountBase,
                        axisLabel: Self.labelsAxis(index, count: days.count) ? date : "",
                        valueLabel: tr("common_dot_join", ["a": date, "b": amount]),
                        accessibilityLabel: day.amountBase > 0 ? tr("sta_day_a11y", dayNumber) : tr("sta_day_a11y_none", dayNumber)
                    )
                })
                Text(tr("sta_day_avg", ["n": String(days.count), "amount": MoneyFormat.string(Money(daily.average, base))]))
                    .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
        }
        SectionHeader(tr("sta_by_member"))
        // design-01: one row per member like "Theo danh mục" (avatar, name, amount · %, proportion bar), highest
        // first; a vertical list, so any group size fits.
        Card {
            VStack(spacing: Spacing.md) {
                ForEach(stats.byMember.sorted { $0.amountBase > $1.amountBase }) { line in
                    VStack(spacing: 6) {
                        HStack(spacing: Spacing.sm) {
                            MemberAvatar(name: line.displayName, seed: line.memberId.rawValue, size: .small)
                                .accessibilityHidden(true)
                            Text(line.displayName).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface).lineLimit(1)
                            Spacer(minLength: Spacing.sm)
                            Text(tr("sta_percent", [
                                "amount": MoneyFormat.string(Money(line.amountBase, base)),
                                "percent": String(stats.percent(of: line.amountBase)),
                            ]))
                            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        }
                        Meter(numerator: line.amountBase, denominator: stats.totalSpent)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// Axis labels: every day up to 7; then first, last and every 4th (8–14 days) / 7th day, dropping the one that
    /// would crowd the last label.
    static func labelsAxis(_ index: Int, count: Int) -> Bool {
        guard count > 7, index != count - 1 else { return true }
        let step = count <= 14 ? 4 : 7
        return index % step == 0 && count - 1 - index >= (step + 1) / 2
    }
}

/// Export footer (SRS-SCR-013-FR-11): sticky shared footer, "Xuất PDF" (online, async job) and "Xuất CSV" (local,
/// works offline) side by side, 56pt outlined, one-line labels.
struct ExportFooter: View {
    let state: ExpenseStatsUiState
    let onIntent: (ExpenseStatsIntent) -> Void

    var body: some View {
        StickyFooter {
            if !state.isOnline { OfflineNote(tr("sta_pdf_need_network")) }
            if case .ready = state.pdf { Text(tr("sta_pdf_ready")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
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
                        // Same look as a footer `SecondaryButton` (56pt outlined pill); ShareLink cannot take its style.
                        Label(tr("sta_export_csv"), systemImage: Icon.spreadsheet)
                            .typeStyle(.titleMedium)
                            .frame(maxWidth: .infinity, minHeight: ComponentSize.buttonMedium)
                            .foregroundStyle(AppColor.primary)
                            .overlay(Capsule().strokeBorder(AppColor.outlineVariant, lineWidth: 1))
                    }
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }
}
