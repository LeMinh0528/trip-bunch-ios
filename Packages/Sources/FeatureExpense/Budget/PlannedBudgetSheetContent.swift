import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

enum PlannedBudgetText {
    /// "Ghi chi" prefill: "{place} · {label}" or the budget item name; line total in its currency (FR-MAP-23).
    static func prefill(_ line: PlannedBudget.Line) -> ExpensePrefill {
        let title = line.kind == .budgetItem || line.cost.label == nil
            ? line.placeName
            : tr("common_dot_join", ["a": line.placeName, "b": line.cost.label ?? ""])
        return ExpensePrefill(
            title: title, amount: line.lineTotal, category: line.kind == .budgetItem ? .other : line.category
        )
    }
}

/// "Khoản dự kiến" full-height sheet, grouped by day; optionally one day only (from SCR-005).
struct PlannedBudgetSheetContent: View {
    let budget: PlannedBudget
    let dayId: DayID?
    let canRecord: Bool
    let canEditBudgetItems: Bool
    let onRecord: (PlannedBudget.Line) -> Void
    let onEditBudgetItem: (PlaceID) -> Void
    let onClose: () -> Void

    var body: some View {
        let days = budget.days.filter { (dayId == nil || $0.id == dayId) && !$0.lines.isEmpty }
        let total = days.reduce(Int64(0)) { $0 + $1.totalBase }
        let lineCount = days.reduce(0) { $0 + $1.lines.count }
        SheetScaffold(
            tr("ext_budget_sheet_title"),
            subtitle: tr("common_dot_join", [
                "a": MoneyFormat.string(Money(total, budget.baseCurrency)), "b": tr("ext_budget_lines", ["n": String(lineCount)]),
            ]),
            onClose: onClose
        ) {
            ForEach(days) { day in
                SectionHeader(tr("wsh_pick_day_row", [
                    "n": String(day.day.index),
                    "date": "\(DateText.weekdayShort(day.day.date)) \(DateText.dayMonth(day.day.date))",
                ])) {
                    MoneyText(Money(day.totalBase, budget.baseCurrency), style: .label)
                }
                GroupedSection {
                    ForEach(day.lines) { line in
                        PlannedLineRow(
                            line: line, canRecord: canRecord,
                            onRecord: { onRecord(line) },
                            onEdit: line.kind == .budgetItem && canEditBudgetItems ? { onEditBudgetItem(line.placeId) } : nil
                        )
                        if line.id != day.lines.last?.id { RowDivider() }
                    }
                }
            }
        }
    }
}

private struct PlannedLineRow: View {
    let line: PlannedBudget.Line
    let canRecord: Bool
    let onRecord: () -> Void
    let onEdit: (() -> Void)?

    var body: some View {
        HStack(spacing: Spacing.md) {
            Button { onEdit?() } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(line.cost.label ?? line.placeName).typeStyle(.bodyStrong).lineLimit(1)
                    Text(detail).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted).lineLimit(2)
                }
                .foregroundStyle(AppColor.onSurface)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(onEdit == nil)
            VStack(alignment: .trailing, spacing: Spacing.xs) {
                MoneyText(line.lineTotal, style: .bodyStrong)
                if canRecord {
                    SmallButton(tr("ext_budget_record"), action: onRecord)
                        .accessibilityLabel("\(tr("ext_budget_record")) \(line.placeName), \(line.cost.label ?? "")")
                }
            }
        }
        .frame(minHeight: TouchTarget.row)
    }

    /// "Đỉnh Langbiang · Theo đầu người = 120.000đ cho 4 người" / "Mục ngân sách".
    private var detail: String {
        let source = line.kind == .budgetItem ? tr("psr_mode_budget_item") : line.placeName
        guard line.cost.type == .perPerson else {
            return tr("common_dot_join", ["a": source, "b": tr("psr_cost_type_total")])
        }
        return tr("common_dot_join", [
            "a": source,
            "b": tr("common_dot_join", [
                "a": MoneyFormat.string(line.cost.amount),
                "b": tr("ext_budget_line_per_person_total", [
                    "amount": MoneyFormat.string(line.lineTotal), "n": String(line.memberCount),
                ]),
            ]),
        ])
    }
}
