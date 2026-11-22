import DesignSystem
import SwiftUI
import TripDomain

/// One pending join request (Owner): requester, chosen name / "Tên mới", time, Duyệt / Từ chối.
struct PendingRequestCard: View {
    let request: JoinRequest
    let sharesPlaceholder: Bool
    let isBusy: Bool
    let onApprove: () -> Void
    let onReject: () -> Void

    var body: some View {
        Card {
            HStack(spacing: Spacing.md) {
                MemberAvatar(name: request.requesterName, seed: request.id.rawValue)
                VStack(alignment: .leading, spacing: 2) {
                    Text(request.requesterName).typeStyle(.bodyStrong)
                    Text(tr("mem_request_line", ["name": chosenName, "time": relativeTime]))
                        .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                    if sharesPlaceholder {
                        Tag(tr("mem_request_same_placeholder"), icon: Icon.warning, style: .warning)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: Spacing.sm) {
                SmallButton(tr("mem_approve"), kind: .primary, action: onApprove)
                SmallButton(tr("mem_reject"), action: onReject)
                if isBusy { ProgressView() }
            }
            .disabled(isBusy)
        }
    }

    private var chosenName: String {
        if let newName = request.newDisplayName { return tr("mem_request_new_name", ["name": newName]) }
        return request.claimName ?? ""
    }

    private var relativeTime: String {
        RelativeDateTimeFormatter().localizedString(for: request.createdAt, relativeTo: Date())
    }
}

#Preview {
    VStack {
        ForEach(MembersPreviewData.requests) { request in
            PendingRequestCard(request: request, sharesPlaceholder: false, isBusy: false, onApprove: {}, onReject: {})
        }
    }
    .padding()
    .background(AppColor.background)
}
