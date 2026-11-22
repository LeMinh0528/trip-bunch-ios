import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// "1 USD = 25.400đ [Tỉ giá trip] = 635.000đ" — editable rate with its source tag (FR-EXP-06).
struct FxCard: View {
    let state: ExpenseFormUiState
    let onIntent: (ExpenseFormIntent) -> Void

    var body: some View {
        Card(style: .soft) {
            HStack(spacing: Spacing.sm) {
                Text(verbatim: "1 \(state.currency.rawValue) =").typeStyle(.body).foregroundStyle(AppColor.onSurfaceMuted)
                TextField(
                    tr("exf_fx_rate_placeholder"),
                    text: Binding(get: { state.fxRateText }, set: { onIntent(.setFxRate($0)) })
                )
                .keyboardType(.decimalPad)
                .typeStyle(.bodyStrong)
                .accessibilityLabel(tr("exf_fx_rate"))
                Text(state.base.rawValue).typeStyle(.body).foregroundStyle(AppColor.onSurfaceMuted)
                Spacer(minLength: 0)
                Tag(sourceLabel, style: state.fxIsStale ? .warning : .neutral)
            }
            if let base = state.preview.amountBase {
                Text(tr("exf_fx_converted", ["amount": MoneyFormat.string(Money(base, state.base))])).typeStyle(.bodyStrong)
            }
            if let error = state.preview.fxError { FieldError(error) }
        }
    }

    private var sourceLabel: String {
        switch state.fxSource {
        case .trip: tr("exf_fx_from_trip")
        case .reference(let date):
            tr("exf_fx_reference", ["date": DateText.dayMonth(date)]) + (state.fxIsStale ? " " + tr("exf_fx_stale") : "")
        case .manual, .sameCurrency: tr("exf_fx_manual")
        }
    }
}
