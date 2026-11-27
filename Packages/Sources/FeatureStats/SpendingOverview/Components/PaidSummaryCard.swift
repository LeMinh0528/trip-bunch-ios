import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// "Đã thanh toán" card (DESIGN): 32pt primary wallet tile + Title Card, Display Small amount (outline at 0đ),
/// currency switch (only with ≥ 2 currencies), bar chart, two 700 figures with their legend icons.
struct PaidSummaryCard: View {
    let totals: SpendingOverview.CurrencyTotals
    let currencies: [CurrencyCode]
    let bars: [BarChart.Bar]
    let onCurrency: (CurrencyCode) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Card {
            HStack(spacing: Spacing.md) {
                Image(systemName: Icon.wallet)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppColor.onPrimary)
                    .frame(width: Tokens.Component.PaidCard.iconTile, height: Tokens.Component.PaidCard.iconTile)
                    .background(AppColor.primary, in: RoundedRectangle(cornerRadius: Tokens.Component.PaidCard.iconTileRadius))
                    .accessibilityHidden(true)
                Text(tr("spo_my_paid")).typeStyle(.titleCard).foregroundStyle(AppColor.onSurface)
                Spacer()
                if currencies.count > 1 {
                    Menu {
                        ForEach(currencies, id: \.self) { code in Button(code.rawValue) { onCurrency(code) } }
                    } label: {
                        Label(totals.currency.rawValue, systemImage: Icon.chevronDown).typeStyle(.labelLarge)
                    }
                }
            }
            MoneyText(MoneyFormat.string(Money(totals.myPaid, totals.currency)), tone: totals.myPaid == 0 ? .muted : .neutral,
                      style: .displaySmall)
            BarChart(bars: bars, showsBaseline: false)
            // Large text: the two figures stack (DESIGN "Cỡ chữ lớn 200%").
            let row = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm)) : AnyLayout(HStackLayout(alignment: .top))
            row {
                figure(Icon.scale, tr("spo_my_share"), totals.myShare)
                if !typeSize.isAccessibilitySize { Spacer() }
                figure(Icon.group, tr("spo_trip_total"), totals.tripTotal)
            }
            .padding(.top, Spacing.xs)
        }
    }

    private func figure(_ icon: String, _ title: String, _ amount: Int64) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            IconMetaLine([.init(icon: icon, text: title)])
            MoneyText(Money(amount, totals.currency), style: .figureMedium)
        }
        .accessibilityElement(children: .combine)
    }
}

/// "Chuyến đã đi" ticket: trip count, favourites, days / destinations on the stub (keeps its wash at 0).
struct TravelTicket: View {
    let travel: SpendingOverview.Travel

    var body: some View {
        TripTicket(
            count: String(travel.tripCount), label: tr("spo_trips"),
            stubs: (TicketStub(value: String(travel.dayCount), label: tr("spo_days")),
                    TicketStub(value: String(travel.destinationCount), label: tr("spo_destinations")))
        ) {
            if travel.favoriteCount > 0 {
                // wireframe `.fav`: amber filled star, 12px text.
                Label {
                    Text(tr("spo_favorites", ["n": String(travel.favoriteCount)]))
                } icon: {
                    Image(systemName: Icon.starFilled).font(.system(size: ComponentSize.iconMeta)).foregroundStyle(AppColor.favorite)
                }
                .typeStyle(.bodySmall)
            }
        }
    }
}

#Preview {
    VStack {
        PaidSummaryCard(totals: StatsPreviewData.month.totals[0], currencies: ["VND", "THB"],
                        bars: SpendingChartBars.make(StatsPreviewData.month, period: .month,
                                                     range: StatsPreviewData.monthRange, currency: .vnd),
                        onCurrency: { _ in })
        PaidSummaryCard(totals: .init(currency: .vnd, tripCount: 0, myPaid: 0, myShare: 0, tripTotal: 0), currencies: [],
                        bars: SpendingChartBars.make(StatsPreviewData.month, period: .week,
                                                     range: StatsPreviewData.monthRange.lowerBound...StatsPreviewData.monthRange.lowerBound.adding(days: 6),
                                                     currency: .vnd),
                        onCurrency: { _ in })
        TravelTicket(travel: StatsPreviewData.month.travel)
    }
    .padding()
    .background(AppColor.contentTray)
}
