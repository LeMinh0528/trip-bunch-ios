import CoreModel
import CoreModelUI
import DesignSystem
import HistoryDomain
import SwiftUI

/// One history row: actor avatar (or system icon), sentence, time; grouped rows expand to their entries.
struct HistoryRowView: View {
    let row: HistoryRow
    let timeZone: TimeZone
    let isExpanded: Bool
    let onOpen: (HistoryEntry) -> Void
    let onToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { row.isGroup ? onToggle() : onOpen(row.head) } label: {
                line(text: HistorySentence.text(for: row), entry: row.head, showsChevron: row.isGroup)
            }
            .buttonStyle(.plain)
            .disabled(!row.isGroup && !row.head.isOpenable)
            .accessibilityAddTraits(row.isGroup || row.head.isOpenable ? .isButton : [])
            .accessibilityHint(row.isGroup ? tr(isExpanded ? "his_collapse" : "his_expand") : "")
            if row.isGroup && isExpanded {
                ForEach(row.entries) { entry in
                    Button { onOpen(entry) } label: {
                        line(text: HistorySentence.text(for: entry), entry: entry, showsChevron: false)
                            .padding(.leading, 52)
                    }
                    .buttonStyle(.plain)
                    .disabled(!entry.isOpenable)
                }
            }
        }
    }

    private func line(text: String, entry: HistoryEntry, showsChevron: Bool) -> some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            if let name = entry.actorName, let id = entry.actorMemberId {
                MemberAvatar(name: name, seed: id.rawValue)
            } else {
                IconTile(Icon.settings)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(text).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface).multilineTextAlignment(.leading)
                Text(DateText.time(entry.occurredAt, timeZone: timeZone)).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: isExpanded ? Icon.chevronUp : Icon.chevronDown)
                    .font(.system(size: ComponentSize.iconSmall))
                    .foregroundStyle(AppColor.onSurfaceVariant)
            }
        }
        .padding(.vertical, Spacing.sm)
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    GroupedSection {
        ForEach(HistoryPreviewData.sections[0].rows) { row in
            HistoryRowView(row: row, timeZone: .current, isExpanded: true, onOpen: { _ in }, onToggle: {})
        }
    }
    .padding()
    .background(AppColor.contentTray)
}
