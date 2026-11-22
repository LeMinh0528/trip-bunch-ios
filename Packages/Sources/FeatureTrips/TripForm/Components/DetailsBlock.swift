import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// "Thêm chi tiết (tuỳ chọn)": dates, colour, card preview, destination, timezone (collapsed in create).
struct DetailsBlock: View {
    let state: TripFormUiState
    let onIntent: (TripFormIntent) -> Void

    var body: some View {
        Card(style: state.isDetailsExpanded ? .plain : .soft) {
            Button { onIntent(.toggleDetails) } label: {
                HStack {
                    Text(tr("trf_more_details")).typeStyle(.bodyStrong).foregroundStyle(AppColor.onSurface)
                    Spacer()
                    Image(systemName: state.isDetailsExpanded ? Icon.chevronUp : Icon.chevronDown)
                        .foregroundStyle(AppColor.onSurfaceMuted)
                }
                .frame(minHeight: TouchTarget.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if state.isDetailsExpanded {
                expanded
            } else {
                Text(tr("trf_more_details_summary")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
        }
    }

    @ViewBuilder private var expanded: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            LocalDateField(label: tr("trf_field_start_date"), date: state.draft.startDate, isEnabled: true) {
                onIntent(.startDateChanged($0))
            }
            LocalDateField(label: tr("trf_field_end_date"), date: state.draft.endDate, isEnabled: state.draft.startDate != nil,
                           minimum: state.draft.startDate) {
                onIntent(.endDateChanged($0))
            }
        }
        if state.datesError { FieldError(tr("trf_error_end_before_start")) }
        FieldLabel(tr("trf_field_color"))
        ColorSwatchRow(selected: state.draft.color) { onIntent(.colorSelected($0)) }
        SectionHeader(tr("trf_preview_label"))
        TripCard(
            icon: state.draft.icon, color: state.draft.color,
            title: state.draft.title.isEmpty ? tr("trf_title_placeholder") : state.draft.title,
            lines: [previewLine]
        )
        FormField(
            tr("trf_field_destination"), placeholder: tr("trf_destination_placeholder"),
            text: Binding(get: { state.draft.destinationName }, set: { onIntent(.destinationChanged($0)) }),
            help: tr("trf_destination_hint"), maxLength: 100
        )
        ListRow(title: tr("trf_field_timezone"), subtitle: TripText.timezone(state.draft.timezone), leadingIcon: Icon.globe)
        HelpText(tr("trf_timezone_hint"))
    }

    private var previewLine: String {
        let dates = DateText.range(state.draft.startDate, state.draft.endDate) ?? tr("trl_no_date")
        let destination = state.draft.destinationName.trimmingCharacters(in: .whitespaces)
        return destination.isEmpty ? dates : tr("trl_card_dates_destination", ["dates": dates, "destination": destination])
    }
}

/// Optional calendar date: "Chưa chọn" until tapped, then a native compact DatePicker + clear (UTC-based LocalDate).
private struct LocalDateField: View {
    let label: String
    let date: LocalDate?
    let isEnabled: Bool
    var minimum: LocalDate?
    let onChange: (LocalDate?) -> Void

    private static let utc = TimeZone(identifier: "UTC") ?? .current

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            FieldLabel(label)
            if let date {
                HStack(spacing: Spacing.xs) {
                    DatePicker(
                        label,
                        selection: Binding(
                            get: { date.startOfDay(in: Self.utc) },
                            set: { onChange(LocalDate($0, in: Self.utc)) }
                        ),
                        in: (minimum?.startOfDay(in: Self.utc) ?? .distantPast)...,
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .environment(\.timeZone, Self.utc)
                    Button { onChange(nil) } label: { Image(systemName: Icon.clear).foregroundStyle(AppColor.onSurfaceMuted) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tr("trf_date_clear"))
                }
            } else {
                SelectField(nil, value: tr("trf_date_none"), leadingIcon: Icon.calendar) {
                    onChange(minimum ?? LocalDate(Date(), in: .current))
                }
                .disabled(!isEnabled)
                .opacity(isEnabled ? 1 : 0.4)
                .accessibilityLabel(label)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 20 trip colours on one horizontal row, scrolled to the selected one.
private struct ColorSwatchRow: View {
    let selected: TripColorKey
    let onSelect: (TripColorKey) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    ForEach(TripColorKey.allCases, id: \.self) { color in
                        Button { onSelect(color) } label: {
                            Circle()
                                .fill(AppColor.trip(color))
                                .frame(width: 32, height: 32)
                                .overlay { if color == selected { Image(systemName: Icon.check).foregroundStyle(Color.white) } }
                                .overlay { Circle().stroke(color == selected ? AppColor.onSurface : Color.clear, lineWidth: 2).padding(-3) }
                                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                        }
                        .buttonStyle(.plain)
                        .id(color)
                        .accessibilityLabel(color.label)
                        .accessibilityAddTraits(color == selected ? .isSelected : [])
                    }
                }
            }
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
        }
    }
}
