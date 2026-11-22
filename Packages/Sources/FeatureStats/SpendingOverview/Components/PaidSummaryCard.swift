import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// "Đã thanh toán" card: big amount, currency switch (only with ≥ 2 currencies), bar chart, share / group total.
struct PaidSummaryCard: View {
    let totals: SpendingOverview.CurrencyTotals
    let currencies: [CurrencyCode]
    let bars: [BarChart.Bar]
    let onCurrency: (CurrencyCode) -> Void

    var body: some View {
        Card {
            HStack {
                Text(tr("spo_my_paid")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                Spacer()
                if currencies.count > 1 {
                    Menu {
                        ForEach(currencies, id: \.self) { code in Button(code.rawValue) { onCurrency(code) } }
                    } label: {
                        Label(totals.currency.rawValue, systemImage: Icon.chevronDown).typeStyle(.label)
                    }
                }
            }
            MoneyText(Money(totals.myPaid, totals.currency), style: .amountMedium)
            BarChart(bars: bars)
            HStack(alignment: .top) {
                figure(tr("spo_my_share"), totals.myShare)
                Spacer()
                figure(tr("spo_trip_total"), totals.tripTotal)
            }
        }
    }

    private func figure(_ title: String, _ amount: Int64) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            MoneyText(Money(amount, totals.currency), style: .bodyStrong)
        }
        .accessibilityElement(children: .combine)
    }
}

/// "Chuyến đã đi": 3 number tiles + favourite count. Stacks vertically at accessibility sizes.
struct TravelTiles: View {
    let travel: SpendingOverview.Travel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Card {
            HStack {
                Text(tr("spo_travel_title")).typeStyle(.bodyStrong)
                Spacer()
                if travel.favoriteCount > 0 {
                    Label(tr("spo_favorites", ["n": String(travel.favoriteCount)]), systemImage: Icon.starFilled)
                        .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
            }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Spacing.sm)) : AnyLayout(HStackLayout(spacing: Spacing.sm))
            layout {
                tile(travel.tripCount, tr("spo_trips"))
                tile(travel.dayCount, tr("spo_days"))
                tile(travel.destinationCount, tr("spo_destinations"))
            }
        }
    }

    private func tile(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(String(value)).typeStyle(.amountMedium)
            Text(label).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .background(AppColor.background, in: RoundedRectangle(cornerRadius: Radius.md))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    VStack {
        PaidSummaryCard(totals: StatsPreviewData.month.totals[0], currencies: ["VND", "THB"],
                        bars: SpendingChartBars.make(StatsPreviewData.month, period: .month,
                                                     range: StatsPreviewData.monthRange, currency: .vnd),
                        onCurrency: { _ in })
        TravelTiles(travel: StatsPreviewData.month.travel)
    }
    .padding()
    .background(AppColor.background)
}
