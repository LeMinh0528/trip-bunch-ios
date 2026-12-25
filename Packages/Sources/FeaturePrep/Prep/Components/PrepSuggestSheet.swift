import CoreModel
import DesignSystem
import PrepDomain
import SwiftUI

/// Gợi ý (SCR-036 §1.1, Owner only): trip-type chips, ticked suggestions by kind, "Thêm n mục".
struct PrepSuggestSheet: View {
    let state: PrepUiState
    let onIntent: (PrepIntent) -> Void

    var body: some View {
        let list = state.suggestions
        let count = state.selectedSuggestions.count
        SheetScaffold(tr("prp_suggest"), subtitle: tr("prp_suggest_body"), onClose: { onIntent(.closeSuggest) }) {
            section(tr("prp_sec_tasks"), list.filter { $0.kind == .task })
            section(tr("prp_sec_items"), list.filter { $0.kind == .item })
        } footer: {
            StickyFooter {
                HStack(spacing: Spacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("prp_suggest_selected", ["n": String(count)])).typeStyle(.figureMedium).foregroundStyle(AppColor.onSurface)
                        Text(tr("prp_suggest_assignee_note")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                    Spacer(minLength: 0)
                    PrimaryButton(tr("prp_suggest_add", ["n": String(count)])) { onIntent(.addSuggestions) }
                        .fixedSize()
                        .disabled(count == 0)
                }
            }
        } pinned: {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    ForEach(PrepTripType.allCases, id: \.self) { type in
                        Chip(tr("prp_type_\(type.rawValue)"), isSelected: state.suggest?.types.contains(type) ?? false) {
                            onIntent(.toggleType(type))
                        }
                    }
                }
                .padding(.horizontal, Spacing.lg)
            }
            .padding(.vertical, Spacing.sm)
        }
    }

    @ViewBuilder private func section(_ title: String, _ items: [PrepSuggestion]) -> some View {
        if !items.isEmpty {
            SectionHeader(title)
            GroupedSection {
                ForEach(items, id: \.self) { s in
                    let exists = state.exists(s)
                    Button { onIntent(.toggleSuggestion(s)) } label: {
                        HStack(spacing: Spacing.md) {
                            CheckboxIndicator(isOn: exists || state.isChecked(s))
                            Text(tr(s.key)).typeStyle(.bodyLarge).foregroundStyle(AppColor.onSurface)
                            Spacer(minLength: 0)
                            if exists { Tag(tr("prp_suggest_exists"), isCompact: true) }
                        }
                        .frame(minHeight: TouchTarget.row)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(exists)
                    .opacity(exists ? 0.6 : 1)
                    if s != items.last { RowDivider() }
                }
            }
        }
    }
}
