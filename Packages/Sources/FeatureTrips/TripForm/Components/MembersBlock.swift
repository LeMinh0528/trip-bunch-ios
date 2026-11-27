import DesignSystem
import SwiftUI

/// Create mode only (SCR-004): owner row fixed first, then placeholder names, "+ Thêm người".
struct MembersBlock: View {
    let state: TripFormUiState
    let onIntent: (TripFormIntent) -> Void

    var body: some View {
        SectionHeader(tr("trf_field_members"))
        GroupedSection {
            HStack(spacing: Spacing.md) {
                MemberAvatar(name: state.ownerName, seed: state.ownerName, size: .small)
                Text(tr("trf_owner_you", ["name": state.ownerName])).typeStyle(.bodyMedium)
                Spacer()
                Tag(tr("mem_role_owner"))
            }
            .frame(minHeight: TouchTarget.row)
            ForEach(state.draft.placeholderNames.indices, id: \.self) { index in
                RowDivider()
                memberRow(index)
            }
            RowDivider()
            Button { onIntent(.addMember) } label: {
                HStack(spacing: Spacing.lg) {
                    Image(systemName: Icon.add).font(.system(size: ComponentSize.iconSmall)).frame(width: ComponentSize.icon)
                    Text(tr("trf_add_member")).typeStyle(.titleSmall)
                }
                .foregroundStyle(AppColor.primary)
                .frame(maxWidth: .infinity, minHeight: TouchTarget.row, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func memberRow(_ index: Int) -> some View {
        let name = state.draft.placeholderNames[index]
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Spacing.md) {
                MemberAvatar(name: name, seed: "new-\(index)", size: .small, isPlaceholder: true)
                TextField(
                    tr("trf_member_name_placeholder"),
                    text: Binding(get: { name }, set: { onIntent(.memberNameChanged(index: index, name: $0)) })
                )
                .typeStyle(.bodyMedium)
                IconButton(Icon.close, accessibilityLabel: tr("trf_member_remove", ["name": name])) {
                    onIntent(.removeMember(index: index))
                }
            }
            if state.isDuplicateMember(at: index) { FieldError(tr("trf_error_duplicate_name")) }
        }
        .frame(minHeight: TouchTarget.row)
    }
}
