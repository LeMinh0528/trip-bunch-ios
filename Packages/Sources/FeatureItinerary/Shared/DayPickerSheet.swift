import CoreModel
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Short sheet with a radio list of days ("Đưa n mục vào ngày nào?", "Chuyển sang ngày…", "Chọn ngày").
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
    @State private var selected: DayID?

    init(
        title: String, options: [Option], initial: DayID? = nil, hint: String? = nil,
        confirmTitle: @escaping (TripDay) -> String, onConfirm: @escaping (DayID) -> Void, onClose: @escaping () -> Void
    ) {
        self.title = title
        self.options = options
        self.hint = hint
        self.confirmTitle = confirmTitle
        self.onConfirm = onConfirm
        self.onClose = onClose
        _selected = State(initialValue: initial ?? options.first?.id)
    }

    var body: some View {
        SheetScaffold(title, onClose: onClose) {
            GroupedSection {
                ForEach(options) { option in
                    Button { selected = option.id } label: { row(option) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(option.id == selected ? .isSelected : [])
                    if option.id != options.last?.id { RowDivider() }
                }
            }
            if let hint { Text(hint).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
        } footer: {
            StickyFooter {
                if let day = options.first(where: { $0.id == selected })?.day {
                    PrimaryButton(confirmTitle(day)) { onConfirm(day.id) }
                }
            }
        }
        .shortSheet()
    }

    private func row(_ option: Option) -> some View {
        let count = String(option.placeCount)
        let sub = option.day.title.map { tr("wsh_pick_day_row_sub", ["title": $0, "k": count]) }
            ?? tr("wsh_pick_day_row_sub_untitled", ["k": count])
        return HStack(spacing: Spacing.md) {
            RadioIndicator(isOn: option.id == selected)
            VStack(alignment: .leading, spacing: 2) {
                Text(ItineraryText.dayRow(option.day)).typeStyle(option.id == selected ? .bodyStrong : .body)
                Text(sub).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
            Spacer()
        }
        .foregroundStyle(AppColor.onSurface)
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
    }
}

/// "Đặt giờ…" wheel picker; result rounded down to 15 minutes (FR-MAP-12).
struct TimePickerSheet: View {
    let initialMinute: Int
    let onConfirm: (Int) -> Void
    let onClose: () -> Void
    @State private var date: Date

    private static let utc = TimeZone(identifier: "UTC") ?? .current

    init(initialMinute: Int, onConfirm: @escaping (Int) -> Void, onClose: @escaping () -> Void) {
        self.initialMinute = initialMinute
        self.onConfirm = onConfirm
        self.onClose = onClose
        _date = State(initialValue: Date(timeIntervalSince1970: TimeInterval(initialMinute * 60)))
    }

    var body: some View {
        SheetScaffold(tr("iti_set_time"), onClose: onClose) {
            DatePicker("", selection: $date, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.timeZone, Self.utc)
                .frame(maxWidth: .infinity)
        } footer: {
            StickyFooter { PrimaryButton(tr("action_done")) { onConfirm(Self.minutes(of: date)) } }
        }
        .shortSheet()
    }

    static func minutes(of date: Date) -> Int {
        let total = Int(date.timeIntervalSince1970) / 60 % (24 * 60)
        return (total < 0 ? total + 1440 : total) / 15 * 15
    }
}
