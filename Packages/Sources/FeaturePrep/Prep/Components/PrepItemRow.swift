import CoreModel
import CoreModelUI
import DesignSystem
import PrepDomain
import SwiftUI
import TripDomain

/// SF Symbols the prep screens use that the shared `Icon` set does not have.
enum PrepIcon {
    static let checklist = "checklist"
    static let suggest = "lightbulb"
    static let due = "calendar"
}

/// "Trước T5 10/12" / "Quá hạn T5 10/12".
enum PrepText {
    static func date(_ date: LocalDate) -> String { "\(DateText.weekdayShort(date)) \(DateText.dayMonth(date))" }
    static func due(_ date: LocalDate, overdue: Bool) -> String { tr(overdue ? "prp_overdue" : "prp_due", ["date": self.date(date)]) }
}

/// One row (SCR-036 §1.1): tick · name (≤ 2 lines) with due / note / sync lines · holder avatar or "Tôi nhận".
struct PrepItemRow: View {
    let item: PrepItem
    let state: PrepUiState
    let onIntent: (PrepIntent) -> Void

    var body: some View {
        let holder = state.assignee(item)
        let overdue = state.isOverdue(item)
        HStack(alignment: .top, spacing: Spacing.md) {
            Button { onIntent(.toggleDone(item.id)) } label: {
                CheckboxIndicator(isOn: item.isDone)
                    .frame(width: TouchTarget.minimum, height: TouchTarget.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(state.isReadOnly)
            .opacity(state.isReadOnly ? 0.45 : 1)
            .padding(.top, -10)
            .accessibilityLabel(item.title)
            .accessibilityValue(item.isDone ? tr("prp_done") : "")
            .accessibilityAddTraits(item.isDone ? [.isButton, .isSelected] : .isButton)

            Button { onIntent(.edit(item.id)) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .typeStyle(.bodyLarge)
                        .strikethrough(item.isDone)
                        .foregroundStyle(item.isDone ? AppColor.onSurfaceVariant : AppColor.onSurface)
                        .lineLimit(2)
                    if let due = item.dueDate, !item.isDone {
                        Label(PrepText.due(due, overdue: overdue), systemImage: PrepIcon.due)
                            .typeStyle(.bodySmall)
                            .foregroundStyle(overdue ? AppColor.error : AppColor.onSurfaceVariant)
                    }
                    if let note = item.note {
                        Text(note).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                    }
                    if item.syncStatus != .synced {
                        Tag(tr("iti_sync_pending"), icon: Icon.sync, style: item.syncStatus == .rejected ? .danger : .neutral, isCompact: true)
                            .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(state.isReadOnly)

            trailing(holder)
        }
        .padding(.vertical, Spacing.sm)
        .frame(minHeight: TouchTarget.row)
    }

    @ViewBuilder private func trailing(_ holder: TripMember?) -> some View {
        if item.isDone {
            if let by = state.member(item.doneBy) { avatar(by) }
        } else if let holder {
            if holder.id == state.me, !state.isReadOnly {
                Button { onIntent(.askUnclaim(item.id)) } label: { avatar(holder) }
                    .buttonStyle(.plain)
                    .accessibilityHint(tr("prp_unclaim"))
            } else {
                avatar(holder)
            }
        } else if state.isReadOnly {
            Text(tr("prp_unassigned")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
        } else {
            TextButton(tr("prp_claim")) { onIntent(.claim(item.id)) }
                .padding(.vertical, -Spacing.sm)
        }
    }

    private func avatar(_ member: TripMember) -> some View {
        MemberAvatar(name: member.displayName, seed: member.id.rawValue, size: .small, isPlaceholder: member.isPlaceholder)
            .frame(minWidth: TouchTarget.minimum, minHeight: 28)
            .accessibilityLabel(member.displayName)
    }
}
