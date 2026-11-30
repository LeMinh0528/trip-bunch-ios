import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// Full-screen sheet choosing exactly one active member (payer, giver, receiver); title follows the field.
struct MemberPickerSheet: View {
    let title: String
    /// Active members only (`ExpenseFormUiState.activeMembers`).
    let members: [TripMember]
    let selected: MemberID?
    let onSelect: (MemberID) -> Void
    let onClose: () -> Void

    var body: some View {
        SheetScaffold(title, subtitle: tr("exf_member_sheet_count", ["n": String(members.count)]), onClose: onClose) {
            MemberPickerList(members: members, marks: .radio(selected: selected), onSelect: { if let id = $0?.id { onSelect(id) } }) {
                MemberPickerLabel(
                    $0, name: ExpenseText.displayName($0), detail: $0.isPlaceholder ? tr("mem_placeholder_label") : nil,
                    avatarSize: .small
                )
            }
        }
    }
}
