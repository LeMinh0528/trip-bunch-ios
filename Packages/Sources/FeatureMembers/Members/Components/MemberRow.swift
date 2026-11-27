import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// Member row: avatar (dashed for placeholders), name, "(của bạn)", role / placeholder state,
/// pencil on my own row (nickname), ⋯ menu for the Owner on other rows.
struct MemberRow: View {
    let member: TripMember
    let canManage: Bool
    let canUnassign: Bool
    let isEnabled: Bool
    let onNickname: () -> Void
    let onRename: () -> Void
    let onRemove: () -> Void
    let onUnassign: () -> Void
    let onMerge: () -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            MemberAvatar(name: member.displayName, seed: member.id.rawValue, isPlaceholder: member.isPlaceholder)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.xs) {
                    Text(member.displayName).typeStyle(.bodyMedium)
                    if member.isMe {
                        Text(tr("common_yours_suffix")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                }
                if member.isPlaceholder {
                    Text(tr("mem_placeholder_label")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: Spacing.sm)
            if !member.isPlaceholder { Tag(member.role.label) }
            trailing
        }
        .frame(minHeight: TouchTarget.row)
    }

    @ViewBuilder private var trailing: some View {
        if member.isMe {
            IconButton(Icon.edit, accessibilityLabel: tr("mem_nickname_edit_a11y"), action: onNickname)
                .disabled(!isEnabled)
        } else if canManage {
            Menu {
                if member.isPlaceholder {
                    Button(tr("mem_rename_placeholder"), action: onRename)
                    Button(tr("mem_merge"), action: onMerge)
                }
                if canUnassign {
                    Button(tr("mem_unassign"), action: onUnassign)
                }
                Button(tr("mem_remove"), role: .destructive, action: onRemove)
            } label: {
                Image(systemName: Icon.more)
                    .font(.system(size: ComponentSize.iconSmall))
                    .foregroundStyle(AppColor.onSurfaceVariant)
                    .frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
            }
            .disabled(!isEnabled)
            .accessibilityLabel(tr("mem_more_actions", ["name": member.displayName]))
        }
    }
}

#Preview {
    GroupedSection {
        ForEach(MembersPreviewData.members) { member in
            MemberRow(
                member: member, canManage: true, canUnassign: member.isClaimed, isEnabled: true,
                onNickname: {}, onRename: {}, onRemove: {}, onUnassign: {}, onMerge: {}
            )
            if member.id != MembersPreviewData.members.last?.id { RowDivider() }
        }
    }
    .padding()
    .background(AppColor.contentTray)
}
