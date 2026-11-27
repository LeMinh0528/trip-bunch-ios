import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI

/// "Chi phí dự kiến": lines of label + amount/currency + Tổng / Theo đầu người, "+ Thêm khoản" (max 20).
/// Budget-item mode: one unlabeled line, no add/remove.
struct CostLinesSection: View {
    let state: PlaceFormUiState
    let onIntent: (PlaceFormIntent) -> Void

    var body: some View {
        if state.isBudgetItem, let line = state.costs.first {
            budgetLine(line, hasError: state.costError(0))
        } else {
            lines
        }
    }

    /// wireframe SCR-007 "Mục ngân sách": the amount field carries the "Chi phí dự kiến" label, segmented below,
    /// straight on the tray (no card, no section label).
    private func budgetLine(_ line: CostLineInput, hasError: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            AmountField(
                tr("psr_field_cost"), text: Binding(get: { line.amountText }, set: { onIntent(.setCostAmount(line.id, $0)) }),
                currency: line.currency, error: hasError ? tr("psr_error_cost_line") : nil,
                onCurrencyTap: { onIntent(.openCurrency(line.id)) }
            )
            SegmentedControl(
                options: [tr("psr_cost_type_total"), tr("psr_cost_type_per_person")],
                selection: Binding(get: { line.type == .total ? 0 : 1 },
                                   set: { onIntent(.setCostType(line.id, $0 == 0 ? .total : .perPerson)) })
            )
        }
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FieldLabel(tr("psr_field_cost")) {
                if !state.isBudgetItem { Text(tr("common_optional")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
            }
            ForEach(Array(state.costs.enumerated()), id: \.offset) { index, line in
                lineEditor(line, hasError: state.costError(index))
            }
            if !state.isBudgetItem && state.costs.count < 20 {
                TextButton(tr("psr_cost_add_line"), icon: Icon.add) { onIntent(.addCost) }
            }
            if !state.isBudgetItem && state.isWishlistTarget && !state.costs.isEmpty {
                HelpText(tr("psr_cost_wishlist_hint"))
            }
        }
    }

    private func lineEditor(_ line: CostLineInput, hasError: Bool) -> some View {
        Card(padding: Spacing.md) {
            if !state.isBudgetItem {
                HStack(spacing: Spacing.sm) {
                    FormField(nil, placeholder: tr("psr_cost_line_label"),
                              text: Binding(get: { line.label }, set: { onIntent(.setCostLabel(line.id, $0)) }), maxLength: nil)
                    IconButton(Icon.delete, accessibilityLabel: tr("psr_cost_remove_line")) { onIntent(.removeCost(line.id)) }
                }
            }
            AmountField(
                nil, text: Binding(get: { line.amountText }, set: { onIntent(.setCostAmount(line.id, $0)) }),
                currency: line.currency, error: hasError ? tr("psr_error_cost_line") : nil,
                onCurrencyTap: { onIntent(.openCurrency(line.id)) }
            )
            SegmentedControl(
                options: [tr("psr_cost_type_total"), tr("psr_cost_type_per_person")],
                selection: Binding(get: { line.type == .total ? 0 : 1 },
                                   set: { onIntent(.setCostType(line.id, $0 == 0 ? .total : .perPerson)) }),
                placement: .card, isSmall: true
            )
        }
    }
}
