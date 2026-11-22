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
        VStack(alignment: .leading, spacing: Spacing.sm) {
            FieldLabel(tr("psr_field_cost")) {
                if !state.isBudgetItem { Text(tr("common_optional")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
            }
            ForEach(Array(state.costs.enumerated()), id: \.offset) { index, line in
                lineEditor(line, hasError: state.costError(index))
            }
            if !state.isBudgetItem && state.costs.count < 20 {
                Button { onIntent(.addCost) } label: {
                    Label(tr("psr_cost_add_line"), systemImage: Icon.add).typeStyle(.label).foregroundStyle(AppColor.primary)
                        .frame(minHeight: TouchTarget.minimum)
                }
                .buttonStyle(.plain)
            }
            if !state.isBudgetItem && state.isWishlistTarget && !state.costs.isEmpty {
                HelpText(tr("psr_cost_wishlist_hint"))
            }
        }
    }

    private func lineEditor(_ line: CostLineInput, hasError: Bool) -> some View {
        Card(style: .soft, padding: Spacing.md) {
            if !state.isBudgetItem {
                HStack(spacing: Spacing.sm) {
                    FormField(nil, placeholder: tr("psr_cost_line_label"),
                              text: Binding(get: { line.label }, set: { onIntent(.setCostLabel(line.id, $0)) }), maxLength: nil)
                    TopBarIconButton(Icon.delete, accessibilityLabel: tr("psr_cost_remove_line")) { onIntent(.removeCost(line.id)) }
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
                                   set: { onIntent(.setCostType(line.id, $0 == 0 ? .total : .perPerson)) })
            )
        }
    }
}
