import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Calendar-like day strip ("T6 / 12 / Ngày 1"), horizontally scrolling; "+ Thêm ngày" at the end (Owner).
struct DayStrip: View {
    let days: [ItineraryOverview.DayPlan]
    let selected: DayID?
    let canAddDay: Bool
    let isOnline: Bool
    let isAddingDay: Bool
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    ForEach(days) { plan in cell(plan).id(plan.id) }
                    if canAddDay {
                        Button { onIntent(.addDay) } label: {
                            Text(tr("iti_add_day")).typeStyle(.label)
                                .padding(.horizontal, Spacing.md)
                                .frame(minHeight: 64)
                                .foregroundStyle(AppColor.primary)
                                .overlay(RoundedRectangle(cornerRadius: Radius.md).stroke(AppColor.outline, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                        }
                        .buttonStyle(.plain)
                        .disabled(!isOnline || isAddingDay)
                    }
                }
                .padding(.vertical, 2)
            }
            .onAppear { if let selected { proxy.scrollTo(selected, anchor: .center) } }
        }
    }

    private func cell(_ plan: ItineraryOverview.DayPlan) -> some View {
        let isOn = plan.id == selected
        return Button { onIntent(.selectDay(plan.id)) } label: {
            VStack(spacing: 2) {
                Text(DateText.weekdayShort(plan.day.date)).typeStyle(.micro)
                Text(String(plan.day.date.day)).typeStyle(.title)
                Text(tr("iti_day_label", ["n": String(plan.day.index)])).typeStyle(.micro)
            }
            .frame(minWidth: 60, minHeight: 64)
            .foregroundStyle(isOn ? AppColor.onPrimary : AppColor.onSurface)
            .background(isOn ? AppColor.primary : AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay { if !isOn { RoundedRectangle(cornerRadius: Radius.md).stroke(AppColor.outline, lineWidth: 1) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("iti_day_strip_a11y", ["n": String(plan.day.index), "date": DateText.full(plan.day.date)]))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
