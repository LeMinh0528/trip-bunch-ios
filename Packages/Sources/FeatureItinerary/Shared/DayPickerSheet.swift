import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Full-screen day picker ("Đưa vào ngày nào?", "Đưa n mục vào ngày nào?", "Chuyển sang ngày…"): one row per day with
/// the radio at the end, a sticky "Đưa vào Ngày k" (off until a day is picked). A trip without days shows the
/// "Chuyến đi chưa có ngày" empty state with "Đặt ngày đi" instead (no footer).
struct DayPickerSheet: View {
    struct Option: Identifiable, Equatable {
        let day: TripDay
        let placeCount: Int
        var id: DayID { day.id }
    }

    let title: String
    let options: [Option]
    let hint: String?
    let confirmTitle: (TripDay) -> String
    let onConfirm: (DayID) -> Void
    let onClose: () -> Void
    /// "Đặt ngày đi" of the no-dates state (Owner → SCR-004 edit).
    let onSetDates: (() -> Void)?
    @State private var selected: DayID?

    init(
        title: String, options: [Option], initial: DayID? = nil, hint: String? = nil,
        confirmTitle: @escaping (TripDay) -> String, onConfirm: @escaping (DayID) -> Void, onClose: @escaping () -> Void,
        onSetDates: (() -> Void)? = nil
    ) {
        self.title = title
        self.options = options
        self.hint = hint
        self.confirmTitle = confirmTitle
        self.onConfirm = onConfirm
        self.onClose = onClose
        self.onSetDates = onSetDates
        _selected = State(initialValue: initial)
    }

    var body: some View {
        SheetScaffold(title, subtitle: rangeText, onClose: onClose) {
            if options.isEmpty {
                EmptyState(illustration: Illustration(.emptyNoDates), title: tr("wsh_no_dates_title"),
                           message: tr("wsh_no_dates_body")) {
                    if let onSetDates { GhostButton(tr("wsh_no_dates_action"), icon: Icon.calendar, action: onSetDates) }
                }
                .padding(.top, 120)
            } else {
                GroupedSection(isFlat: true) {
                    ForEach(options) { option in
                        Button { selected = option.id } label: { row(option) }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(option.id == selected ? .isSelected : [])
                        if option.id != options.last?.id { RowDivider() }
                    }
                }
                if let hint { Text(hint).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
            }
        } footer: {
            if !options.isEmpty {
                StickyFooter {
                    if let day = options.first(where: { $0.id == selected })?.day {
                        PrimaryButton(confirmTitle(day)) { onConfirm(day.id) }
                    } else {
                        PrimaryButton(tr("wsh_pick_day_none")) {}.disabled(true)
                    }
                }
            }
        }
        .fullHeightSheet()
    }

    /// "3 ngày · 12/12 – 14/12".
    private var rangeText: String? {
        guard let first = options.first?.day, let last = options.last?.day else { return nil }
        return tr("wsh_pick_day_range", [
            "n": String(options.count), "start": DateText.dayMonth(first.date), "end": DateText.dayMonth(last.date),
        ])
    }

    private func row(_ option: Option) -> some View {
        let count = String(option.placeCount)
        let sub = tr("wsh_pick_day_row_sub", ["k": count])
        let date = "\(DateText.weekdayShort(option.day.date)) \(DateText.dayMonth(option.day.date))"
        return HStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("wsh_pick_day_row", ["n": String(option.day.index), "date": date]))
                    .typeStyle(option.id == selected ? .titleSmall : .bodyMedium)
                Text(sub).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
            Spacer()
            RadioIndicator(isOn: option.id == selected)
        }
        .foregroundStyle(AppColor.onSurface)
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
    }
}

#Preview("Single · selected") {
    DayPickerSheet(
        title: tr("wsh_pick_day_single"), options: PreviewData.dayOptions, initial: PreviewData.day2,
        hint: tr("wsh_pick_day_hint_timed", ["start": "18:00", "end": "20:00"]),
        confirmTitle: { tr("wsh_pick_day_confirm", ["k": String($0.index)]) }, onConfirm: { _ in }, onClose: {}
    )
}

#Preview("Multi · selected") {
    DayPickerSheet(
        title: tr("wsh_pick_day", ["n": "2"]), options: PreviewData.dayOptions, initial: PreviewData.day2,
        hint: tr("wsh_pick_day_hint_mixed"),
        confirmTitle: { tr("wsh_pick_day_confirm", ["k": String($0.index)]) }, onConfirm: { _ in }, onClose: {}
    )
}

#Preview("Multi · none") {
    DayPickerSheet(
        title: tr("wsh_pick_day", ["n": "2"]), options: PreviewData.dayOptions, hint: tr("wsh_pick_day_hint_mixed"),
        confirmTitle: { tr("wsh_pick_day_confirm", ["k": String($0.index)]) }, onConfirm: { _ in }, onClose: {}
    )
}
