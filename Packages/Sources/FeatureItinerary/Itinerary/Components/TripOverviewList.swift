import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// "Toàn chuyến": one card per day, ≤ 3 items then "+n mục nữa", "{n} điểm · {budget}"; tap → that day's sheet (FR-39).
struct TripOverviewList: View {
    let days: [ItineraryOverview.DayPlan]
    let currency: CurrencyCode
    let canAddDay: Bool
    let isOnline: Bool
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        ForEach(days) { plan in
            Button { onIntent(.openDaySheet(plan.id)) } label: { card(plan) }.buttonStyle(.plain)
        }
        if canAddDay {
            SecondaryButton(tr("iti_add_day")) { onIntent(.addDay) }.disabled(!isOnline)
        }
    }

    private func card(_ plan: ItineraryOverview.DayPlan) -> some View {
        let items = plan.timeline.overviewPreview()
        // wireframe `.card` + `.day-li`: `.b` title, 13px lines 3pt apart with a 38pt time column, `.m` summary.
        return Card {
            HStack {
                Text(Self.title(plan.day)).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface).lineLimit(2)
                Spacer()
                Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconChip)).foregroundStyle(AppColor.onSurfaceVariant)
            }
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(items.shown.enumerated()), id: \.offset) { _, item in
                    HStack(spacing: Spacing.sm) {
                        Text(item.start.map(DateText.clock(minutes:)) ?? tr("iti_untimed_mark"))
                            .foregroundStyle(AppColor.onSurfaceVariant).frame(width: 38, alignment: .leading)
                        Text(item.name).foregroundStyle(AppColor.onSurface).lineLimit(1)
                    }
                    .font(TypeStyle.bodyMedium.font(size: 14))
                    .monospacedDigit()
                    .frame(minHeight: 20)  // 14px text on the body's 20px line
                }
            }
            if items.more > 0 {
                Text(tr("iti_trip_more_items", ["n": String(items.more)])).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
            // Empty day: "Chưa có hoạt động" instead of "0 điểm · 0đ".
            Text(plan.timeline.placeCount == 0 && plan.budgetBase == 0 ? tr("iti_day_card_empty") : tr("iti_trip_row_summary", [
                "n": String(plan.timeline.placeCount), "budget": ItineraryText.money(plan.budgetBase, currency),
            ]))
            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
        }
        .accessibilityElement(children: .combine)
    }

    static func title(_ day: TripDay) -> String { ItineraryText.dayRow(day) }
}
