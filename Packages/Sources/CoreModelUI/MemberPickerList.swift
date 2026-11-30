import CoreModel
import DesignSystem
import SwiftUI
import TripDomain

/// The list part of every member picker (payer, receiver, payer filter, history actor, owner transfer, merge target):
/// a flat grouped section, one full-width tappable row per member with dividers between. `marks: .radio` adds the
/// radio on the right and, with `allTitle`, an "everyone" row on top that picks nil. Each feature keeps its own
/// sheet chrome and decides what a row shows (`label`, leading-aligned; a `Spacer` in it pushes the rest trailing).
public struct MemberPickerList<Label: View>: View {
    public enum Marks: Equatable {
        case none
        case radio(selected: MemberID?)
    }

    private let members: [TripMember]
    private let marks: Marks
    private let allTitle: String?
    private let onSelect: (TripMember?) -> Void
    private let label: (TripMember) -> Label

    public init(
        members: [TripMember], marks: Marks = .none, allTitle: String? = nil,
        onSelect: @escaping (TripMember?) -> Void, @ViewBuilder label: @escaping (TripMember) -> Label
    ) {
        self.members = members
        self.marks = marks
        self.allTitle = allTitle
        self.onSelect = onSelect
        self.label = label
    }

    public var body: some View {
        GroupedSection(isFlat: true) {
            if let allTitle {
                row(nil) { Text(allTitle).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface) }
            }
            ForEach(members) { member in
                if allTitle != nil || member.id != members.first?.id { RowDivider() }
                row(member) { label(member) }
            }
        }
    }

    private func row(_ member: TripMember?, @ViewBuilder content: () -> some View) -> some View {
        let isSelected = if case .radio(let selected) = marks { selected == member?.id } else { false }
        return Button { onSelect(member) } label: {
            HStack(spacing: Spacing.md) {
                HStack(spacing: Spacing.md) { content() }.frame(maxWidth: .infinity, alignment: .leading)
                if case .radio = marks { RadioIndicator(isOn: isSelected) }
            }
            .frame(minHeight: TouchTarget.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Avatar + name row label of a member picker (placeholders get the dashed avatar).
public struct MemberPickerLabel: View {
    private let member: TripMember
    private let name: String
    private let detail: String?
    private let avatarSize: MemberAvatar.Size

    public init(_ member: TripMember, name: String? = nil, detail: String? = nil, avatarSize: MemberAvatar.Size = .medium) {
        self.member = member
        self.name = name ?? member.displayName
        self.detail = detail
        self.avatarSize = avatarSize
    }

    public var body: some View {
        MemberAvatar(name: member.displayName, seed: member.id.rawValue, size: avatarSize, isPlaceholder: member.isPlaceholder)
        VStack(alignment: .leading, spacing: 2) {
            Text(name).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
            if let detail { Text(detail).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
        }
    }
}
