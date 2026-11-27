import CoreModel
import DesignSystem
import HistoryDomain
import SwiftUI
import TripDomain

/// "Tất cả · Chi phí · … · Người thực hiện ▾" chip row (single category + one actor).
struct HistoryFilterBar: View {
    let filter: HistoryFilter
    let actorName: String?
    let onCategory: (HistoryCategory?) -> Void
    let onActor: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                Chip(tr("his_filter_all"), isSelected: filter.category == nil) { onCategory(nil) }
                ForEach(HistoryCategory.allCases, id: \.self) { category in
                    Chip(tr("his_cat_\(category.rawValue)"), isSelected: filter.category == category) { onCategory(category) }
                }
                Chip(actorName ?? tr("his_filter_actor"), isSelected: actorName != nil, trailingIcon: Icon.chevronDown, action: onActor)
            }
        }
    }
}

/// Short sheet listing trip members for the actor filter.
struct ActorPickerSheet: View {
    let members: [TripMember]
    let selected: MemberID?
    let onSelect: (MemberID?) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                SheetTitle(tr("his_filter_actor"))
                GroupedSection(isFlat: true) {
                    option(name: tr("his_filter_all"), id: nil)
                    ForEach(members) { member in
                        RowDivider()
                        option(name: member.displayName, id: member.id)
                    }
                }
            }
            .padding(Spacing.lg)
        }
        .shortSheet()
    }

    private func option(name: String, id: MemberID?) -> some View {
        Button { onSelect(id) } label: {
            HStack {
                Text(name).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                Spacer()
                RadioIndicator(isOn: id == selected)
            }
            .frame(minHeight: TouchTarget.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    HistoryFilterBar(filter: HistoryFilter(category: .expense), actorName: nil, onCategory: { _ in }, onActor: {})
        .padding()
}
