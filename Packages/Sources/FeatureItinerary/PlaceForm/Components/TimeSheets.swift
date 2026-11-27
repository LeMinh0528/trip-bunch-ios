import CoreModelUI
import DesignSystem
import SwiftUI
import UIKit

/// SCR-007 "Giờ bắt đầu / Thời lượng": one bordered card of two rows, value in a chip; a row opens its wheel sheet.
struct TimeCard: View {
    let state: PlaceFormUiState
    let onIntent: (PlaceFormIntent) -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg)
        VStack(spacing: 0) {
            row(.start, icon: Icon.clock, label: tr("psr_field_start_time"), sub: nil,
                value: state.startMinute.map(DateText.clock(minutes:)))
            RowDivider()
            row(.duration, icon: Icon.hourglass, label: tr("psr_field_duration"),
                sub: state.endMinute.map { tr("psr_time_ends_at", ["time": DateText.clock(minutes: $0)]) },
                value: ItineraryText.duration(state.duration))
        }
        .padding(.horizontal, Spacing.lg)
        .background(AppColor.card, in: shape)
        .overlay(shape.strokeBorder(AppColor.outlineVariant, lineWidth: 1))
    }

    private func row(_ sheet: PlaceFormUiState.TimeSheet, icon: String, label: String, sub: String?, value: String?) -> some View {
        Button { onIntent(.openTimeSheet(sheet)) } label: {
            HStack(spacing: Spacing.md) {
                Image(systemName: icon).font(.system(size: ComponentSize.iconSmall)).foregroundStyle(AppColor.onSurfaceVariant)
                    .frame(width: ComponentSize.icon)
                VStack(alignment: .leading, spacing: 0) {
                    Text(label).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                    if let sub { Text(sub).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
                }
                Spacer(minLength: Spacing.sm)
                ValueChip(text: value ?? tr("psr_time_unset"), isUnset: value == nil, isActive: state.timeSheet == sheet)
            }
            .padding(.vertical, Spacing.md)
            .frame(minHeight: TouchTarget.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// Value of a time row: surface-container-high pill (primary-container while its sheet is open).
private struct ValueChip: View {
    let text: String
    let isUnset: Bool
    let isActive: Bool

    var body: some View {
        Text(text)
            .typeStyle(isUnset ? .bodyMedium : .titleSmall)
            .foregroundStyle(isActive ? AppColor.onPrimaryContainer : (isUnset ? AppColor.onSurfaceVariant : AppColor.onSurface))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minWidth: 64)
            .background(isActive ? AppColor.primaryContainer : AppColor.surfaceContainerHigh, in: RoundedRectangle(cornerRadius: Radius.sm))
    }
}

/// "Giờ bắt đầu" wheel: HH : mm (24 h, 5-minute steps, both cyclic).
struct StartTimeSheet: View {
    let initialMinute: Int
    let duration: Int
    let canClear: Bool
    let onDone: (Int) -> Void
    let onClear: () -> Void
    let onClose: () -> Void
    @State private var hour: Int
    @State private var minute: Int

    init(initialMinute: Int, duration: Int, canClear: Bool, onDone: @escaping (Int) -> Void,
         onClear: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.initialMinute = initialMinute
        self.duration = duration
        self.canClear = canClear
        self.onDone = onDone
        self.onClear = onClear
        self.onClose = onClose
        _hour = State(initialValue: initialMinute / 60 % 24)
        _minute = State(initialValue: initialMinute % 60 / 5 * 5)
    }

    var body: some View {
        let start = hour * 60 + minute
        SheetScaffold(tr("psr_field_start_time"), onClose: onClose) {
            WheelPicker(columns: [
                .values(Array(0..<24), $hour, cyclic: true, label: tr("psr_picker_unit_hours")),
                .text(":"),
                .values(Array(stride(from: 0, to: 60, by: 5)), $minute, cyclic: true, label: tr("psr_picker_unit_minutes")),
            ])
            .padding(.horizontal, Spacing.lg)
        } footer: {
            TimeSheetFooter(
                title: tr("psr_time_range", ["start": DateText.clock(minutes: start), "end": DateText.clock(minutes: min(start + duration, 1440))]),
                sub: tr("psr_picker_duration_line", ["duration": ItineraryText.duration(duration)])
            ) { onDone(start) }
        } trailing: {
            if canClear { TextButton(tr("psr_start_sheet_clear"), action: onClear) }
        }
        .shortSheet()
    }
}

/// "Thời lượng" wheel: hours 0–24 and minutes 00/15/30/45 (15–1440 minutes, FR-MAP-04); Xong off outside that range.
struct DurationSheet: View {
    let startMinute: Int?
    let onDone: (Int) -> Void
    let onClose: () -> Void
    @State private var hours: Int
    @State private var minutes: Int

    init(initial: Int, startMinute: Int?, onDone: @escaping (Int) -> Void, onClose: @escaping () -> Void) {
        self.startMinute = startMinute
        self.onDone = onDone
        self.onClose = onClose
        _hours = State(initialValue: min(initial / 60, 24))
        _minutes = State(initialValue: initial % 60 / 15 * 15)
    }

    var body: some View {
        let total = hours * 60 + minutes
        let isValid = (15...1440).contains(total)
        SheetScaffold(tr("psr_field_duration"), subtitle: tr("psr_duration_sheet_range"), onClose: onClose) {
            WheelPicker(columns: [
                .values(Array(0...24), $hours, padded: false, label: tr("psr_picker_unit_hours")),
                .text(tr("psr_picker_unit_hours"), isUnit: true),
                .values([0, 15, 30, 45], $minutes, label: tr("psr_picker_unit_minutes")),
                .text(tr("psr_picker_unit_minutes"), isUnit: true),
            ])
            .padding(.horizontal, Spacing.lg)
        } footer: {
            TimeSheetFooter(
                title: ItineraryText.duration(total),
                sub: startMinute.map { start in
                    tr("psr_time_range", ["start": DateText.clock(minutes: start), "end": DateText.clock(minutes: min(start + total, 1440))])
                } ?? tr("psr_picker_no_start"),
                isEnabled: isValid
            ) { onDone(total) }
        }
        .shortSheet()
    }
}

/// Native UIPickerView: ONE selection band across every column (SwiftUI's wheel Picker draws one per Picker) and
/// cyclic columns (rows repeated `loops` times, re-centred after each pick so the wheel never runs out).
private struct WheelPicker: UIViewRepresentable {
    enum Column {
        case values([Int], Binding<Int>, cyclic: Bool = false, padded: Bool = true, label: String)
        case text(String, isUnit: Bool = false)
    }

    let columns: [Column]

    func makeCoordinator() -> Coordinator { Coordinator(columns) }

    func makeUIView(context: Context) -> UIPickerView {
        let view = UIPickerView()
        view.dataSource = context.coordinator
        view.delegate = context.coordinator
        context.coordinator.sync(view)
        return view
    }

    func updateUIView(_ view: UIPickerView, context: Context) {
        context.coordinator.columns = columns
        context.coordinator.sync(view)
    }

    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        static let loops = 200
        var columns: [Column]

        init(_ columns: [Column]) { self.columns = columns }

        /// Shows the bound values; a cyclic column already on the right value (in any loop) is left where it is.
        func sync(_ view: UIPickerView) {
            for (component, column) in columns.enumerated() {
                guard case let .values(values, selection, cyclic, _, _) = column,
                      let index = values.firstIndex(of: selection.wrappedValue) else { continue }
                let current = view.selectedRow(inComponent: component)
                if cyclic, current >= 0, current % values.count == index { continue }
                view.selectRow(cyclic ? values.count * (Self.loops / 2) + index : index, inComponent: component, animated: false)
            }
        }

        func numberOfComponents(in _: UIPickerView) -> Int { columns.count }

        func pickerView(_: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
            guard case let .values(values, _, cyclic, _, _) = columns[component] else { return 1 }
            return values.count * (cyclic ? Self.loops : 1)
        }

        func pickerView(_: UIPickerView, rowHeightForComponent _: Int) -> CGFloat { 44 }

        func pickerView(_: UIPickerView, widthForComponent component: Int) -> CGFloat {
            switch columns[component] {
            case .values: 72
            case let .text(text, isUnit): isUnit ? max(40, (text as NSString).size(withAttributes: [.font: Self.unitFont]).width + 8) : 16
            }
        }

        func pickerView(_: UIPickerView, viewForRow row: Int, forComponent component: Int, reusing view: UIView?) -> UIView {
            let label = (view as? UILabel) ?? UILabel()
            switch columns[component] {
            case let .values(values, _, _, padded, _):
                let value = values[row % values.count]
                label.text = padded ? String(format: "%02d", value) : String(value)
                label.font = Self.valueFont
                label.textColor = UIColor(AppColor.onSurface)
                label.textAlignment = .center
            case let .text(text, isUnit):
                label.text = text
                label.font = isUnit ? Self.unitFont : Self.valueFont
                label.textColor = UIColor(isUnit ? AppColor.onSurfaceVariant : AppColor.onSurface)
                label.textAlignment = isUnit ? .left : .center
                label.isAccessibilityElement = false
            }
            return label
        }

        func pickerView(_ view: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            guard case let .values(values, selection, cyclic, _, _) = columns[component] else { return }
            let index = row % values.count
            selection.wrappedValue = values[index]
            if cyclic { view.selectRow(values.count * (Self.loops / 2) + index, inComponent: component, animated: false) }
        }

        func pickerView(_: UIPickerView, accessibilityLabelForComponent component: Int) -> String? {
            guard case let .values(_, _, _, _, label) = columns[component] else { return nil }
            return label
        }

        private static let valueFont = UIFont(name: "BeVietnamPro-SemiBold", size: 24) ?? .monospacedDigitSystemFont(ofSize: 24, weight: .semibold)
        private static let unitFont = UIFont(name: "BeVietnamPro-Medium", size: 15) ?? .systemFont(ofSize: 15, weight: .medium)
    }
}

/// Footer of the time sheets: summary on the left, "Xong" on the right.
private struct TimeSheetFooter: View {
    let title: String
    let sub: String
    var isEnabled = true
    let onDone: () -> Void

    var body: some View {
        StickyFooter {
            HStack(spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).typeStyle(.figureMedium).foregroundStyle(AppColor.onSurface)
                    Text(sub).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                PrimaryButton(tr("psr_picker_done"), action: onDone)
                    .fixedSize()
                    .disabled(!isEnabled)
                    .environment(\.buttonSize, .regular)
            }
        }
    }
}
