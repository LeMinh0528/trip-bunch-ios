import CoreModel
import CoreModelUI
import Money
import DesignSystem
import ExpenseDomain
import SwiftUI

/// FX block (wireframe 05 `.fxbox`): "1 USD = 25.400 ₫ [Tỉ giá chuyến đi]" over "= 635.000đ", "Sửa" on the right
/// opens the rate field (FR-EXP-06). The field stays open while the rate is missing or invalid.
struct FxCard: View {
    let state: ExpenseFormUiState
    let onIntent: (ExpenseFormIntent) -> Void
    @State private var isEditing = false
    @FocusState private var isRateFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Large text: "Sửa" goes under the rate instead of beside it (11-adapt.html).
        let row = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.sm))
        Card(style: .soft) {
            row {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.sm) {
                        if showsField {
                            Text(verbatim: "1 \(state.currency.rawValue) =").typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
                            TextField(
                                tr("exf_fx_rate_placeholder"),
                                text: Binding(get: { state.fxRateText }, set: { onIntent(.setFxRate($0)) })
                            )
                            .keyboardType(.decimalPad)
                            .focused($isRateFocused)
                            .onChange(of: isRateFocused) { isFocused in
                                // Typing into a field shown only because the rate was missing keeps it open.
                                if isFocused { isEditing = true }
                                onIntent(.fxRateFocusChanged(isFocused))
                            }
                            .typeStyle(.titleCard)
                            .fixedSize()
                            .accessibilityLabel(tr("exf_fx_edit_a11y"))
                            Text(state.base.rawValue).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
                        } else {
                            // wireframe `.fxbox`: "1 USD = 25.400đ" as `.m`, whole rates grouped.
                            Text(tr("exf_fx_line", [
                                "currency": state.currency.rawValue, "rate": displayRate.rate, "base": displayRate.base,
                            ]).trimmingCharacters(in: .whitespaces))
                            .typeStyle(.bodySmall).monospacedDigit().foregroundStyle(AppColor.onSurfaceVariant)
                        }
                    }
                    Tag(sourceLabel, style: state.fxIsStale ? .warning : .neutral)
                    if let base = state.preview.amountBase {
                        Text(tr("exf_fx_converted", ["amount": MoneyFormat.string(Money(base, state.base))]))
                            .typeStyle(.titleMedium).monospacedDigit()  // `.fxbox .b` 16
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !showsField {
                    TextButton(tr("exf_fx_edit"), icon: Icon.edit) { isEditing = true }
                        .accessibilityLabel(tr("exf_fx_edit_a11y"))
                }
            }
            if let error = state.preview.fxError { FieldError(error) }
        }
    }

    /// "25.400đ" (money format, symbol attached) for a whole rate into a whole-unit base; else "0.92 €".
    private var displayRate: (rate: String, base: String) {
        if Currency.exponent(state.base) == 0, let whole = Int64(state.fxRateText) {
            return (MoneyFormat.string(Money(whole, state.base)), "")
        }
        return (state.fxRateText, MoneyFormat.symbol(state.base))
    }

    private var showsField: Bool { isEditing || state.fxRateText.isEmpty || state.preview.fxError != nil }

    private var sourceLabel: String {
        switch state.fxSource {
        case .trip: tr("exf_fx_from_trip")
        case .reference(let date):
            tr("exf_fx_reference", ["date": DateText.dayMonth(date)]) + (state.fxIsStale ? " " + tr("exf_fx_stale") : "")
        case .manual, .sameCurrency: tr("exf_fx_manual")
        }
    }
}
