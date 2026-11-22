import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import UIKit

/// Place-mode fields: title, note, reference link (E1), category, address, start time (day only), duration.
struct PlaceFields: View {
    let state: PlaceFormUiState
    let onIntent: (PlaceFormIntent) -> Void

    private static let utc = TimeZone(identifier: "UTC") ?? .current

    var body: some View {
        FormField(tr("psr_field_title"), text: bind(state.name) { .setName($0) }, maxLength: 200)
        TextAreaField(tr("psr_field_note"), placeholder: tr("exf_note"), text: bind(state.note) { .setNote($0) }, maxLength: 2000)
        FormField(
            tr("psr_field_url"), placeholder: tr("psr_field_url_placeholder"), text: bind(state.url) { .setURL($0) },
            error: state.urlError ? tr("psr_error_url") : nil, keyboard: .URL
        )
        CategoryQuickRow(selected: state.category, onSelect: { onIntent(.setCategory($0)) },
                         onShowAll: { onIntent(.openCategorySheet) })
        FormField(tr("psr_field_address"), text: bind(state.address) { .setAddress($0) }, maxLength: 200)
        if !state.isWishlistTarget { startTime }
        duration
    }

    @ViewBuilder private var startTime: some View {
        FieldLabel(tr("psr_field_start_time"))
        if let minute = state.startMinute {
            HStack {
                DatePicker(
                    "", selection: Binding(
                        get: { Date(timeIntervalSince1970: TimeInterval(minute * 60)) },
                        set: { onIntent(.setStartMinute(TimePickerSheet.minutes(of: $0))) }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
                .environment(\.timeZone, Self.utc)
                Spacer()
                SmallButton(tr("iti_clear_time"), kind: .secondary) { onIntent(.setStartMinute(nil)) }
            }
        } else {
            SmallButton(tr("iti_set_time"), icon: Icon.clock) { onIntent(.setStartMinute(9 * 60)) }
        }
    }

    /// 15-minute steps, 0 = not set (FR-MAP-04: 15–1440).
    private var duration: some View {
        let label = tr(state.isWishlistTarget ? "psr_field_duration_suggested" : "psr_field_duration")
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            FieldLabel(label)
            Stepper(
                value: Binding(get: { state.durationMinutes ?? 0 }, set: { onIntent(.setDuration($0 == 0 ? nil : $0)) }),
                in: 0...1440, step: 15
            ) {
                Text(state.durationMinutes.map(ItineraryText.duration) ?? tr("psr_duration_none")).typeStyle(.body)
            }
            .accessibilityLabel(label)
            if state.durationError { FieldError(tr("psr_error_duration")) }
        }
    }

    private func bind(_ value: String, _ intent: @escaping (String) -> PlaceFormIntent) -> Binding<String> {
        Binding(get: { value }, set: { onIntent(intent($0)) })
    }
}
