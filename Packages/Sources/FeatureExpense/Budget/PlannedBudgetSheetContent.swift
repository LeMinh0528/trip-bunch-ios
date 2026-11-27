import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import Foundation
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

/// "Khoản dự kiến" full-height sheet (DESIGN "Khối theo ngày"): sheet head with the total, one collapsible block per
/// day; only today (trip under way) or the first day is open by default. Optionally one day only (from SCR-005).
struct PlannedBudgetSheetContent: View {
    let budget: PlannedBudget
    let dayId: DayID?
    let canRecord: Bool
    let canEditBudgetItems: Bool
    let onRecord: (PlannedBudget.Line) -> Void
    let onEditBudgetItem: (PlaceID) -> Void
    let onClose: () -> Void
    /// Today in the trip timezone while the trip is under way (opens that day); nil → the first day opens.
    var today: LocalDate?
    /// nil until the user toggles a block: then `defaultOpen` applies.
    @State private var openDays: Set<DayID>?

    var body: some View {
        let days = budget.days.filter { (dayId == nil || $0.id == dayId) && !$0.lines.isEmpty }
        // Budget items of a trip without dates: no day block, trip-level sheet only.
        let undated = dayId == nil ? budget.undated : []
        let total = days.reduce(Int64(0)) { $0 + $1.totalBase } + undated.reduce(Int64(0)) { $0 + ($1.lineTotalBase ?? 0) }
        let lineCount = days.reduce(0) { $0 + $1.lines.count } + undated.count
        SheetScaffold(
            tr("ext_budget_sheet_title"),
            subtitle: tr("ext_budget_sheet_summary", ["days": String(days.count), "n": String(lineCount)]),
            onClose: onClose
        ) {
            ForEach(days) { day in
                DayBlock(
                    title: tr("iti_day_label", ["n": String(day.day.index)]),
                    meta: tr("ext_budget_day_meta", [
                        "date": tr("ext_group_day", ["weekday": DateText.weekdayShort(day.day.date), "date": DateText.dayMonth(day.day.date)]),
                        "n": String(day.lines.count),
                    ]),
                    total: MoneyFormat.string(Money(day.totalBase, budget.baseCurrency)),
                    isOpen: openBinding(day.id, days: days),
                    isInSheet: true
                ) {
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
            ForEach(undated) { line in
                PlannedLineRow(
                    line: line, canRecord: canRecord, onRecord: { onRecord(line) },
                    onEdit: canEditBudgetItems ? { onEditBudgetItem(line.placeId) } : nil
                )
            }
        } trailing: {
            VStack(alignment: .trailing, spacing: 0) {
                Text(tr("ext_budget_sheet_total")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                Text(MoneyFormat.string(Money(total, budget.baseCurrency)))
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func defaultOpen(_ days: [PlannedBudget.Day]) -> Set<DayID> {
        let id = days.first { today != nil && $0.day.date == today }?.id ?? days.first?.id
        return id.map { [$0] } ?? []
    }

    private func openBinding(_ id: DayID, days: [PlannedBudget.Day]) -> Binding<Bool> {
        Binding(
            get: { (openDays ?? defaultOpen(days)).contains(id) },
            set: { isOpen in
                var current = openDays ?? defaultOpen(days)
                if isOpen { current.insert(id) } else { current.remove(id) }
                openDays = current
            }
        )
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
                    Text(line.cost.label ?? line.placeName).typeStyle(.titleSmall).lineLimit(1)
                    Text(detail).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                }
                .foregroundStyle(AppColor.onSurface)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .allowsHitTesting(onEdit != nil)  // read-only lines keep full contrast
            VStack(alignment: .trailing, spacing: Spacing.xs) {
                MoneyText(line.lineTotal, style: .titleSmall)
                if canRecord {
                    SmallButton(tr("ext_budget_record"), isCompact: true, action: onRecord)
                        .accessibilityLabel(tr("common_dot_join", ["a": tr("ext_budget_record"), "b": line.cost.label ?? line.placeName]))
                }
            }
        }
        .padding(.vertical, Spacing.sm)
        .frame(minHeight: TouchTarget.row)
    }

    /// "Đỉnh Langbiang · 30.000đ × 4" / "Mục ngân sách" / "Đồi chè · Tổng".
    private var detail: String {
        if line.kind == .budgetItem { return tr("psr_mode_budget_item") }
        guard line.cost.type == .perPerson else {
            return tr("common_dot_join", ["a": line.placeName, "b": tr("psr_cost_type_total")])
        }
        return tr("ext_budget_line_per_person", [
            "place": line.placeName, "amount": MoneyFormat.string(line.cost.amount), "n": String(line.memberCount),
        ])
    }
}
