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
        let items = Self.preview(plan.timeline)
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
            Text(tr("iti_trip_row_summary", [
                "n": String(plan.timeline.placeCount), "budget": ItineraryText.money(plan.budgetBase, currency),
            ]))
            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
        }
        .accessibilityElement(children: .combine)
    }

    static func title(_ day: TripDay) -> String { ItineraryText.dayRow(day) }

    /// Timed items by start, then untimed by position; first 3 shown (FR-MAP-13).
    /// TODO(domain): `preview { items, moreCount }` of the read model belongs in ItineraryDomain.
    static func preview(_ timeline: DayTimeline) -> (shown: [(start: Int?, name: String)], more: Int) {
        let timed = (timeline.blocks.map(\.place) + timeline.overflows.flatMap { $0.places.map { $0.place } })
        var seen = Set<PlaceID>()
        let ordered = timed.filter { seen.insert($0.id).inserted }.sorted { ($0.startMinute ?? 0) < ($1.startMinute ?? 0) }
        let timedItems: [(start: Int?, name: String)] = ordered.map { (start: $0.startMinute, name: $0.name) }
        let untimedItems: [(start: Int?, name: String)] = timeline.untimed.map { (start: nil, name: $0.name) }
        let all = timedItems + untimedItems
        return (Array(all.prefix(3)), max(0, all.count - 3))
    }
}
