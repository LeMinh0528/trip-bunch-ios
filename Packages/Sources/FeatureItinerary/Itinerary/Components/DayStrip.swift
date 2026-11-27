import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Day chips ("Ngày 1 T7 12/12"), horizontally scrolling and fading at the right edge (DESIGN "Chip ngày");
/// "+ Thêm ngày" at the end (Owner).
struct DayStrip: View {
    let days: [ItineraryOverview.DayPlan]
    let selected: DayID?
    let canAddDay: Bool
    let isOnline: Bool
    let isAddingDay: Bool
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            DayChipRow {
                ForEach(days) { plan in
                    DayChip(
                        day: tr("iti_day_label", ["n": String(plan.day.index)]),
                        detail: tr("iti_day_cell", ["weekday": DateText.weekdayShort(plan.day.date), "date": DateText.dayMonth(plan.day.date)]),
                        isSelected: plan.id == selected
                    ) { onIntent(.selectDay(plan.id)) }
                    .accessibilityLabel(tr("iti_day_strip_a11y", ["n": String(plan.day.index), "date": DateText.full(plan.day.date)]))
                    .id(plan.id)
                }
                if canAddDay {
                    Button { onIntent(.addDay) } label: {
                        Text(tr("iti_add_day"))
                            .typeStyle(.labelLarge)
                            .padding(.horizontal, 14)
                            .frame(height: 36)
                            .foregroundStyle(AppColor.primary)
                            .overlay(Capsule().strokeBorder(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                            .frame(minHeight: TouchTarget.minimum)
                    }
                    .buttonStyle(.plain)
                    .disabled(!isOnline || isAddingDay)
                }
            }
            .onAppear { if let selected { proxy.scrollTo(selected, anchor: .center) } }
        }
    }
}
