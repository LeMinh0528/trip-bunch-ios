import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// Waiting for approval: me → clock → Owner hand-off, the chosen name, 3 steps, cancel.
struct PendingRequestSection: View {
    let request: JoinRequest
    let ownerName: String
    let isBusy: Bool
    let onCancel: () -> Void

    private var chosenName: String { request.claimName ?? request.newDisplayName ?? request.requesterName }

    var body: some View {
        VStack(spacing: Spacing.md) {
            HStack(spacing: Spacing.md) {
                MemberAvatar(name: chosenName, seed: "me", size: .large)
                Image(systemName: Icon.clock)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(AppColor.onWarningContainer)
                    .frame(width: 40, height: 40)
                    .background(AppColor.warningContainer, in: Circle())
                MemberAvatar(name: ownerName, seed: "owner", size: .large)
            }
            .accessibilityHidden(true)
            Text(tr("join_pending", ["owner": ownerName])).typeStyle(.title).accessibilityAddTraits(.isHeader)
            Tag(tr("join_you_chose", ["name": chosenName]), icon: Icon.user, style: .warning)
            Card {
                StepRow(index: 1, icon: Icon.check, title: tr("join_step_sent", ["time": DateText.time(request.createdAt, timeZone: .current)]),
                        subtitle: nil, state: .done)
                StepRow(index: 2, icon: Icon.clock, title: tr("join_step_waiting", ["owner": ownerName]),
                        subtitle: tr("join_step_waiting_sub", ["owner": ownerName]), state: .current)
                StepRow(index: 3, icon: Icon.enter, title: tr("join_step_enter"), subtitle: tr("join_step_enter_sub"), state: .upcoming)
            }
            GhostButton(tr("join_cancel_request"), action: onCancel).disabled(isBusy)
        }
    }
}

private struct StepRow: View {
    enum StepState { case done, current, upcoming }

    let index: Int
    let icon: String
    let title: String
    let subtitle: String?
    let state: StepState

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(foreground)
                .frame(width: 28, height: 28)
                .background(background, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).typeStyle(.bodyStrong)
                if let subtitle { Text(subtitle).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tr("common_dot_join", ["a": tr("common_counter", ["count": String(index), "max": "3"]), "b": title]))
    }

    private var background: Color {
        switch state {
        case .done: AppColor.primary
        case .current: AppColor.warningContainer
        case .upcoming: AppColor.outline
        }
    }

    private var foreground: Color {
        switch state {
        case .done: AppColor.onPrimary
        case .current: AppColor.onWarningContainer
        case .upcoming: AppColor.onSurfaceMuted
        }
    }
}

#Preview {
    PendingRequestSection(request: JoinPreviewData.pendingRequest, ownerName: "Trang", isBusy: false, onCancel: {})
        .padding()
        .background(AppColor.background)
}
