import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import UIKit

/// Place-mode fields: title, note, reference link (E1), category, address, start time + duration card.
struct PlaceFields: View {
    let state: PlaceFormUiState
    let onIntent: (PlaceFormIntent) -> Void

    var body: some View {
        FormField(tr("psr_field_title"), placeholder: tr("psr_field_title_placeholder"), text: bind(state.name) { .setName($0) },
                  maxLength: 200)
        TextAreaField(tr("psr_field_note"), placeholder: tr("psr_field_note_placeholder"), text: bind(state.note) { .setNote($0) },
                      maxLength: 2000)
        FormField(
            tr("psr_field_url"), placeholder: tr("psr_field_url_placeholder"), text: bind(state.url) { .setURL($0) },
            error: state.urlError ? tr("psr_error_url") : nil, keyboard: .URL
        )
        CategoryQuickRow(selected: state.category, onSelect: { onIntent(.setCategory($0)) },
                         onShowAll: { onIntent(.openCategorySheet) })
        FormField(tr("psr_field_address"), placeholder: tr("psr_field_address_placeholder"),
                  text: bind(state.address) { .setAddress($0) }, maxLength: 200,
                  onFocusLost: { onIntent(.addressFocusLost) })
        LocationSection(state: state, onIntent: onIntent)
        // wireframe SCR-007: one "Giờ bắt đầu / Thời lượng" card, also for Wishlist items.
        TimeCard(state: state, onIntent: onIntent)
            .sheet(item: Binding(get: { state.timeSheet }, set: { if $0 == nil { onIntent(.closeTimeSheet) } })) { sheet in
                switch sheet {
                case .start:
                    StartTimeSheet(
                        initialMinute: state.startSheetMinute, duration: state.duration, canClear: state.startMinute != nil,
                        onDone: { onIntent(.setStartMinute($0)) }, onClear: { onIntent(.setStartMinute(nil)) },
                        onClose: { onIntent(.closeTimeSheet) }
                    )
                case .duration:
                    DurationSheet(initial: state.duration, startMinute: state.startMinute,
                                  onDone: { onIntent(.setDuration($0)) }, onClose: { onIntent(.closeTimeSheet) })
                }
            }
    }

    private func bind(_ value: String, _ intent: @escaping (String) -> PlaceFormIntent) -> Binding<String> {
        Binding(get: { value }, set: { onIntent(intent($0)) })
    }
}
