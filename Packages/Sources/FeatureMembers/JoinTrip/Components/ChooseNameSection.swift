import CoreModel
import DesignSystem
import SwiftUI
import TripDomain

/// "Bạn là ai trong nhóm?" radio group + "Không thấy tên mình?" new-name field.
struct ChooseNameSection: View {
    let placeholders: [TripMember]
    let selected: MemberID?
    let newName: String
    let newNameError: String?
    let ownerName: String
    let onSelect: (MemberID) -> Void
    let onNewName: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(tr("join_who_are_you")).typeStyle(.titleCard).foregroundStyle(AppColor.onSurface).padding(.top, Spacing.sm)
                .accessibilityAddTraits(.isHeader)
            if !placeholders.isEmpty {
                GroupedSection {
                    ForEach(placeholders) { member in
                        Button { onSelect(member.id) } label: {
                            HStack(spacing: Spacing.md) {
                                RadioIndicator(isOn: member.id == selected)
                                MemberAvatar(name: member.displayName, seed: member.id.rawValue)
                                Text(member.displayName).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                                Spacer()
                            }
                            .frame(minHeight: TouchTarget.row)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(member.id == selected ? [.isSelected, .isButton] : .isButton)
                        if member.id != placeholders.last?.id { RowDivider() }
                    }
                }
            }
            SectionHeader(tr("join_not_in_list"))
            FormField(
                nil, placeholder: tr("join_new_name"), text: Binding(get: { newName }, set: { onNewName($0) }),
                error: newNameError, maxLength: 50, leadingIcon: Icon.userAdd
            )
            if !newName.isEmpty && newNameError == nil {
                HelpText(tr("join_new_name_help", ["owner": ownerName]))
            }
        }
    }
}

#Preview {
    ChooseNameSection(
        placeholders: JoinPreviewData.preview.unclaimedPlaceholders, selected: nil, newName: "Khoa", newNameError: nil,
        ownerName: "Trang", onSelect: { _ in }, onNewName: { _ in }
    )
    .padding()
    .background(AppColor.contentTray)
}
