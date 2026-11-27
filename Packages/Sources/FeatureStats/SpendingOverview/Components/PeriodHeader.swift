import DesignSystem
import ExpenseDomain
import SwiftUI

/// Header-band controls of the Stats tab: Tuần / Tháng / Năm + "‹ label ›" stepper (› disabled at the current period;
/// tapping the label returns to the current period).
struct PeriodHeader: View {
    let period: StatsPeriod
    let label: String
    let canGoNext: Bool
    let onPeriod: (StatsPeriod) -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onCurrent: () -> Void

    var body: some View {
        VStack(spacing: Spacing.sm) {
            BandSegmentedControl(
                options: StatsPeriod.allCases.map { tr("spo_period_\($0.rawValue)") },
                selection: Binding(
                    get: { StatsPeriod.allCases.firstIndex(of: period) ?? 1 },
                    set: { onPeriod(StatsPeriod.allCases[$0]) }
                )
            )
            HStack {
                BandIconButton(Icon.chevronLeft, accessibilityLabel: tr("spo_prev_period"), action: onPrevious)
                Spacer()
                Button(action: onCurrent) {
                    Text(label).typeStyle(.titleMedium).foregroundStyle(AppColor.onSurface)
                }
                .buttonStyle(.plain)
                Spacer()
                BandIconButton(Icon.chevronRight, accessibilityLabel: tr("spo_next_period"), action: onNext)
                    .disabled(!canGoNext)
            }
            .padding(.horizontal, -Spacing.md)
        }
    }
}

#Preview {
    PeriodHeader(period: .month, label: "Tháng 11/2026", canGoNext: false, onPeriod: { _ in }, onPrevious: {}, onNext: {}, onCurrent: {})
        .padding()
        .background(AppColor.headerBand)
}
