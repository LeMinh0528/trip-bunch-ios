import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// Waiting for approval: me → clock → Owner hand-off, the chosen name, 3 steps ("Huỷ yêu cầu" is in the footer).
struct PendingRequestSection: View {
    let request: JoinRequest
    let ownerName: String

    private var chosenName: String { request.claimName ?? request.newDisplayName ?? request.requesterName }

    var body: some View {
        VStack(spacing: Spacing.sm) {
            // wireframe `.hero-wait`: tonal-to-white card; `pending-approval.svg`: you → pulsing clock → Organizer.
            VStack(spacing: 6) {
                PendingApprovalIllustration()
                Text(tr("join_pending", ["owner": ownerName])).typeStyle(.titleLarge).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Tag(tr("join_you_chose", ["name": chosenName]), icon: Icon.user, style: .warning)
            }
            .padding(.top, 20)
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(colors: [AppColor.secondaryContainer, AppColor.card], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: Radius.lg)
            )
            .panelShadow(cornerRadius: Radius.lg)
            Card {
                VStack(alignment: .leading, spacing: 0) {
                    StepRow(index: 1, icon: Icon.check, title: tr("join_step_sent", ["time": DateText.time(request.createdAt, timeZone: .current)]),
                            subtitle: nil, state: .done, hasNext: true)
                    StepRow(index: 2, icon: Icon.clock, title: tr("join_step_waiting", ["owner": ownerName]),
                            subtitle: tr("join_step_waiting_sub", ["owner": ownerName]), state: .current, hasNext: true)
                    StepRow(index: 3, icon: Icon.enter, title: tr("join_step_enter"), subtitle: tr("join_step_enter_sub"),
                            state: .upcoming, hasNext: false)
                }
            }
        }
    }
}

/// wireframe `.steps .st`: 28pt dot, 2pt connector to the next step (primary once done), 16pt between steps;
/// done = primary ✓ + 600 title, current = amber ring + glow, upcoming = tray dot + muted 500 title.
private struct StepRow: View {
    enum StepState { case done, current, upcoming }

    let index: Int
    let icon: String
    let title: String
    let subtitle: String?
    let state: StepState
    let hasNext: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(foreground)
                .frame(width: 28, height: 28)
                .background(background, in: Circle())
                .overlay(Circle().strokeBorder(border, lineWidth: 2))
                .background(state == .current ? Circle().fill(AppColor.warning.opacity(0.16)).padding(-5).opacity(isDimmed ? 0.4 : 1) : nil)
                // `loop.pendingDot`: the waiting glow blinks 0.4 ↔ 1 every 1.2 s; static with Reduce Motion.
                .onAppear {
                    guard state == .current, !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: Tokens.Motion.Loop.pendingDot / 2).repeatForever(autoreverses: true)) { isDimmed = true }
                }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).typeStyle(state == .done ? .titleSmall : .bodyMedium)
                    .fontWeight(state == .done ? .semibold : (state == .upcoming ? .medium : .regular))
                    .foregroundStyle(state == .upcoming ? AppColor.onSurfaceVariant : AppColor.onSurface)
                if let subtitle { Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
            }
            .padding(.top, 3)
            .padding(.bottom, hasNext ? Spacing.lg : 0)
            Spacer(minLength: 0)
        }
        // Connector under the dot down to the next step (overlay = the row's full height).
        .overlay(alignment: .topLeading) {
            if hasNext {
                Rectangle().fill(state == .done ? AppColor.primary : AppColor.outlineVariant)
                    .frame(width: 2).padding(.top, 30).padding(.bottom, 2).padding(.leading, 13)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tr("common_dot_join", ["a": tr("common_counter", ["count": String(index), "max": "3"]), "b": title]))
    }

    private var background: Color {
        switch state {
        case .done: AppColor.primary
        case .current: AppColor.warningContainer
        case .upcoming: AppColor.surface
        }
    }

    private var border: Color {
        switch state {
        case .done: AppColor.primary
        case .current: AppColor.warning
        case .upcoming: AppColor.outlineVariant
        }
    }

    private var foreground: Color {
        switch state {
        case .done: AppColor.onPrimary
        case .current: AppColor.onWarningContainer
        case .upcoming: AppColor.onSurfaceVariant
        }
    }
}
