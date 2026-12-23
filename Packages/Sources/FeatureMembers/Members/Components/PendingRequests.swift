import CoreModel
import DesignSystem
import SwiftUI
import TripDomain

/// "{n} người chờ duyệt" entry card (Owner, online; wireframe `.card.reqentry`): up to 3 overlapping 28pt avatars,
/// title, requester names on one line, chevron. `requests` newest first. Opens the pending sheet.
struct PendingEntryCard: View {
    let requests: [JoinRequest]
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            Card(padding: 0) {
                HStack(spacing: Spacing.md) {
                    HStack(spacing: -10) {
                        ForEach(requests.prefix(3)) { request in
                            MemberAvatar(name: request.requesterName, seed: request.id.rawValue, size: .stackMedium)
                                .overlay(Circle().stroke(AppColor.card, lineWidth: 2))
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("mem_pending_entry_title", ["n": String(requests.count)]))
                            .typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                        Text(names).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: Icon.chevronRight)
                        .font(.system(size: ComponentSize.iconSmall))
                        .foregroundStyle(AppColor.onSurfaceVariant)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, Spacing.md)
                .padding(.leading, Spacing.lg)
                .padding(.trailing, Spacing.md)
                .frame(minHeight: 72)
            }
            .contentShape(RoundedRectangle(cornerRadius: Radius.md))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    /// 1: "{a}"; 2: "{a} và {b}"; ≥ 3: "{a}, {b} và {n} người khác".
    private var names: String {
        let names = requests.map(\.requesterName)
        switch names.count {
        case 0: return ""
        case 1: return names[0]
        case 2: return tr("mem_pending_entry_names_two", ["a": names[0], "b": names[1]])
        default: return tr("mem_pending_entry_names_more", ["a": names[0], "b": names[1], "n": String(names.count - 2)])
        }
    }
}

/// Full-height "Chờ duyệt" sheet: every request (newest first) in one card, one row each with × (Từ chối) and
/// ✓ (Duyệt), sent at once without a confirmation.
struct PendingRequestsSheet: View {
    let requests: [JoinRequest]
    let busy: Set<String>
    let canWrite: Bool
    /// Offline: the sheet stays open with dimmed buttons under a banner.
    var isOnline = true
    let onApprove: (JoinRequestID) -> Void
    let onReject: (JoinRequestID) -> Void
    let onClose: () -> Void

    var body: some View {
        SheetScaffold(
            tr("mem_pending_sheet_title"), subtitle: tr("mem_pending_sheet_subtitle", ["n": String(requests.count)]),
            onClose: onClose
        ) {
            if !isOnline { Banner(tr("mem_need_network"), style: .warning, icon: Icon.offline) }
            GroupedSection(isFlat: true) {
                ForEach(requests) { request in
                    PendingRequestRow(
                        request: request, isEnabled: canWrite && !busy.contains(request.id.rawValue),
                        onApprove: { onApprove(request.id) }, onReject: { onReject(request.id) }
                    )
                    if request.id != requests.last?.id { RowDivider() }
                }
            }
        }
        .fullHeightSheet()
    }
}

/// One request (wireframe `.req`): 32pt avatar, requester, "Nhận tên {placeholder}" / "Tên mới: {name}",
/// 36pt round × (outlined) and ✓ (primary) with 44pt hit areas.
private struct PendingRequestRow: View {
    let request: JoinRequest
    let isEnabled: Bool
    let onApprove: () -> Void
    let onReject: () -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            MemberAvatar(name: request.requesterName, seed: request.id.rawValue, size: .stack)
            VStack(alignment: .leading, spacing: 2) {
                Text(request.requesterName).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                Text(subline).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) {
                roundButton(Icon.close, isFilled: false, label: tr("mem_reject_a11y", ["name": request.requesterName]), action: onReject)
                roundButton(Icon.check, isFilled: true, label: tr("mem_approve_a11y", ["name": request.requesterName]), action: onApprove)
            }
            .padding(.trailing, -Spacing.xs)  // the ✓ circle, not its hit area, lines up with the card edge
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.38)
        }
        .frame(minHeight: 64)
    }

    private var subline: String {
        if let newName = request.newDisplayName { return tr("mem_request_new_name", ["name": newName]) }
        return tr("mem_request_claim", ["name": request.claimName ?? ""])
    }

    private func roundButton(_ icon: String, isFilled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: ComponentSize.iconSmall - 2, weight: .semibold))
                .foregroundStyle(isFilled ? AppColor.onPrimary : AppColor.onSurfaceVariant)
                .frame(width: 36, height: 36)
                .background(isFilled ? AppColor.primary : Color.clear, in: Circle())
                .overlay { if !isFilled { Circle().strokeBorder(AppColor.outline, lineWidth: 1) } }
                .frame(width: TouchTarget.minimum, height: TouchTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

#Preview("Entry card") {
    PendingEntryCard(requests: MembersPreviewData.manyRequests) {}
        .padding()
        .background(AppColor.contentTray)
}

#Preview("Pending sheet") {
    PendingRequestsSheet(requests: MembersPreviewData.manyRequests, busy: [], canWrite: true,
                         onApprove: { _ in }, onReject: { _ in }, onClose: {})
}
