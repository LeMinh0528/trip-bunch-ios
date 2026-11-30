import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// Short sheet with one name field: add placeholder, or my nickname in the trip.
struct MemberNameSheet: View {
    let title: String
    let actionTitle: String
    let name: String
    let error: String?
    let isBusy: Bool
    let onNameChange: (String) -> Void
    let onSubmit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            SheetTitle(title)
            FormField(
                nil, placeholder: tr("mem_placeholder_name_hint"),
                text: Binding(get: { name }, set: { onNameChange($0) }), error: error, maxLength: 50
            )
            PrimaryButton(actionTitle, isLoading: isBusy, action: onSubmit)
                .disabled(TripRules.isValidMemberName(name) == false)
        }
        .padding(Spacing.lg)
        .shortSheet()
    }
}

/// "Gộp vào thành viên…": pick a real member to absorb the placeholder.
struct MergeTargetSheet: View {
    let placeholder: TripMember
    let candidates: [TripMember]
    let onPick: (TripMember) -> Void
    let onClose: () -> Void

    var body: some View {
        SheetScaffold(tr("mem_merge_pick_title", ["name": placeholder.displayName]), onClose: onClose) {
            MemberPickerList(members: candidates, onSelect: { if let member = $0 { onPick(member) } }) { MemberPickerLabel($0) }
        }
        .fullHeightSheet()
    }
}

#Preview("Name sheet") {
    MemberNameSheet(title: "Thêm tên giữ chỗ", actionTitle: "Lưu", name: "Lan", error: "Tên này đã có trong nhóm",
                    isBusy: false, onNameChange: { _ in }, onSubmit: {})
}

#Preview("Merge sheet") {
    MergeTargetSheet(placeholder: MembersPreviewData.members[2], candidates: Array(MembersPreviewData.members.prefix(2)), onPick: { _ in }, onClose: {})
}
