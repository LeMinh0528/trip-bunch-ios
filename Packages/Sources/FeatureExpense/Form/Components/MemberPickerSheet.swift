import CoreModel
import DesignSystem
import SwiftUI
import TripDomain

/// Full-screen sheet choosing exactly one active member (payer, giver, receiver); title follows the field.
struct MemberPickerSheet: View {
    let title: String
    let members: [TripMember]
    let selected: MemberID?
    let onSelect: (MemberID) -> Void
    let onClose: () -> Void

    var body: some View {
        let active = members.filter(\.isActive)
        SheetScaffold(title, subtitle: tr("exf_member_sheet_count", ["n": String(active.count)]), onClose: onClose) {
            GroupedSection(isFlat: true) {
                ForEach(active) { member in
                    Button { onSelect(member.id) } label: {
                        HStack(spacing: Spacing.md) {
                            MemberAvatar(name: member.displayName, seed: member.id.rawValue, size: .small,
                                         isPlaceholder: member.isPlaceholder)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ExpenseText.displayName(member)).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                                if member.isPlaceholder {
                                    Text(tr("mem_placeholder_label")).typeStyle(.bodySmall)
                                        .foregroundStyle(AppColor.onSurfaceVariant)
                                }
                            }
                            Spacer()
                            RadioIndicator(isOn: member.id == selected)
                        }
                        .frame(minHeight: TouchTarget.row)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(member.id == selected ? .isSelected : [])
                    if member.id != active.last?.id { RowDivider() }
                }
            }
        }
    }
}
