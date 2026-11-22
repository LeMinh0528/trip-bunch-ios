import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// "Theo danh mục" row: thumb, label, "amount · n%", meter.
struct CategoryShareRow: View {
    let share: SpendingOverview.CategoryShare
    let total: Int64

    var body: some View {
        HStack(spacing: Spacing.md) {
            CategoryThumb(share.category)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack {
                    Text(share.category.label).typeStyle(.body)
                    Spacer()
                    Text(tr("spo_percent", [
                        "amount": MoneyFormat.string(Money(share.myShare, share.currency)), "percent": String(percent),
                    ]))
                    .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
                Meter(numerator: share.myShare, denominator: total)
            }
        }
        .frame(minHeight: TouchTarget.row)
        .accessibilityElement(children: .combine)
    }

    private var percent: Int64 { total > 0 ? share.myShare * 100 / total : 0 }
}

/// "Theo chuyến đi" row → SCR-013. Amounts in the trip's own currency.
struct TripSpendingRow: View {
    let trip: SpendingOverview.TripRow
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            TripCard(icon: trip.icon, color: trip.color, title: trip.title, lines: lines) {
                if trip.isFavorite {
                    Image(systemName: Icon.starFilled).foregroundStyle(AppColor.warning)
                        .accessibilityLabel(tr("trl_tab_favorites"))
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var lines: [String] {
        var meta = [tr("spo_days_in_period", ["n": String(trip.daysInPeriod)])]
        if let dates = DateText.range(trip.startDate, trip.endDate) { meta.insert(dates, at: 0) }
        if let destination = trip.destinationName { meta.append(destination) }
        let joined = meta.dropFirst().reduce(meta[0]) { tr("common_dot_join", ["a": $0, "b": $1]) }
        return [
            joined,
            tr("common_dot_join", ["a": tr("spo_my_paid"), "b": MoneyFormat.string(Money(trip.myPaid, trip.baseCurrency))]),
            tr("common_dot_join", ["a": tr("spo_my_share"), "b": MoneyFormat.string(Money(trip.myShare, trip.baseCurrency))]),
        ]
    }
}

#Preview {
    VStack {
        CategoryShareRow(share: StatsPreviewData.month.byCategory[0], total: 2_900_000)
        TripSpendingRow(trip: StatsPreviewData.month.trips[0]) {}
    }
    .padding()
    .background(AppColor.background)
}
