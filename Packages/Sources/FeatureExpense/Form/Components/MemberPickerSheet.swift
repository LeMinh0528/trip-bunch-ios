import CoreModel
import DesignSystem
import SwiftUI
import TripDomain

/// Short sheet choosing exactly one member (payer, giver, receiver).
struct MemberPickerSheet: View {
    let members: [TripMember]
    let selected: MemberID?
    let onSelect: (MemberID) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(members.filter(\.isActive)) { member in
                    Button { onSelect(member.id) } label: {
                        HStack(spacing: Spacing.md) {
                            MemberAvatar(name: member.displayName, seed: member.id.rawValue, size: .small,
                                         isPlaceholder: member.isPlaceholder)
                            Text(ExpenseText.displayName(member)).typeStyle(.body).foregroundStyle(AppColor.onSurface)
                            Spacer()
                            RadioIndicator(isOn: member.id == selected)
                        }
                        .frame(minHeight: TouchTarget.row)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(member.id == selected ? .isSelected : [])
                    RowDivider()
                }
            }
            .padding(Spacing.lg)
        }
        .background(AppColor.surface)
    }
}
