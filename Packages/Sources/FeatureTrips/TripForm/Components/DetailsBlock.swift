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
        // wireframe: collapsed = dashed soft card with the summary line; open = header row + fields on the tray.
        if state.isDetailsExpanded {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                header
                expanded
            }
        } else {
            Card(style: .soft) {
                header
                Text(tr("trf_more_details_summary")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
        }
    }

    private var header: some View {
            Button { onIntent(.toggleDetails) } label: {
                HStack {
                    Text(tr("trf_more_details")).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                    Spacer()
                    Image(systemName: state.isDetailsExpanded ? Icon.chevronUp : Icon.chevronDown)
                        .foregroundStyle(AppColor.onSurfaceVariant)
                }
                .frame(minHeight: TouchTarget.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
    }

    @ViewBuilder private var expanded: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            dateField(tr("trf_field_start_date"), state.draft.startDate, isEnabled: !state.datesLocked)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                dateField(tr("trf_field_end_date"), state.draft.endDate, isEnabled: !state.datesLocked && state.draft.startDate != nil)
                if state.draft.startDate == nil { HelpText(tr("trf_end_date_need_start")) }
            }
        }
        if state.datesError { FieldError(tr("trf_error_end_before_start")) }
        FieldLabel(tr("trf_field_color"))
        ColorSwatchRow(selected: state.draft.color) { onIntent(.colorSelected($0)) }
        SectionHeader(tr("trf_preview_label"))
        TripCard(
            icon: state.draft.icon, color: state.draft.color,
            title: state.draft.title.isEmpty ? tr("trf_title_placeholder") : state.draft.title,
            meta: [previewMeta]
        )
        FormField(
            tr("trf_field_destination"), placeholder: tr("trf_destination_placeholder"),
            text: Binding(get: { state.draft.destinationName }, set: { onIntent(.destinationChanged($0)) }),
            help: tr("trf_destination_hint"), maxLength: 100
        )
        // Create: opens the timezone sheet; edit: read only (FR-TRIP-11). Wireframe: one white group, the hint under a line.
        GroupedSection {
            Button { onIntent(.openSheet(.timezone)) } label: {
                ListRow(title: tr("trf_field_timezone"), subtitle: TripText.timezone(state.draft.timezone), leadingIcon: Icon.globe,
                        leadingTile: true, showsChevron: state.isCreate)
            }
            .buttonStyle(.plain)
            .disabled(!state.isCreate)
            RowDivider()
            Label { Text(tr("trf_timezone_hint")) } icon: { Image(systemName: Icon.info).font(.system(size: ComponentSize.iconMeta)) }
                .typeStyle(.bodySmall)
                .foregroundStyle(AppColor.onSurfaceVariant)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Spacing.sm)
        }
    }

    /// Date box (dd/mm/yyyy) opening the "Chọn ngày đi" sheet; dimmed while disabled.
    private func dateField(_ label: String, _ date: LocalDate?, isEnabled: Bool) -> some View {
        SelectField(label, value: date.map(DateText.full) ?? tr("trf_date_none"), leadingIcon: Icon.calendar, isCompact: true) {
            onIntent(.openSheet(.dates))
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.38)
        .frame(maxWidth: .infinity)
    }

    private var previewMeta: [IconMetaLine.Item] {
        let dates = DateText.range(state.draft.startDate, state.draft.endDate) ?? tr("trl_no_date")
        let destination = state.draft.destinationName.trimmingCharacters(in: .whitespaces)
        var items = [IconMetaLine.Item(icon: Icon.calendar, text: dates)]
        if !destination.isEmpty { items.append(IconMetaLine.Item(icon: Icon.pin, text: destination)) }
        return items
    }
}

/// 20 trip colours on one horizontal row, scrolled to the selected one.
private struct ColorSwatchRow: View {
    let selected: TripColorKey
    let onSelect: (TripColorKey) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                // wireframe `.swatches.row1`: 36pt dots 10 apart; selected = ✓ + 2pt ring in its own colour 2pt out.
                HStack(spacing: 10) {
                    ForEach(TripColorKey.allCases, id: \.self) { color in
                        Button { onSelect(color) } label: {
                            Circle()
                                .fill(AppColor.trip(color))
                                .frame(width: 36, height: 36)
                                .overlay { if color == selected { Image(systemName: Icon.check).font(.system(size: 16, weight: .semibold)).foregroundStyle(AppColor.onPrimary) } }
                                .overlay { Circle().strokeBorder(color == selected ? AppColor.trip(color) : Color.clear, lineWidth: 2).padding(-4) }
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
