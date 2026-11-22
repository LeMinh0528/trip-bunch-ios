import SwiftUI

/// Per-entity sync tag (FR-SYNC-05): nothing when synced, amber "chờ đồng bộ", red "Bị từ chối" (+ reason).
public struct SyncBadge: View {
    public enum State: Sendable { case synced, pending, rejected }

    private let state: State
    private let showsSynced: Bool

    /// `showsSynced`: detail screens show "đã đồng bộ" explicitly (SCR-012).
    public init(state: State, showsSynced: Bool = false) {
        self.state = state
        self.showsSynced = showsSynced
    }

    public var body: some View {
        switch state {
        case .pending: Tag(tr("sync_badge_pending_short"), icon: Icon.sync, style: .warning)
        case .rejected: Tag(tr("err_rejected_badge"), icon: Icon.alert, style: .danger)
        case .synced:
            if showsSynced { Tag(tr("sync_badge_synced_short"), icon: Icon.checkCircle) }
        }
    }
}

/// Trip-level sync tag in the band (SCR-028): "n mục chờ đồng bộ" or "Đồng bộ đang dừng"; hidden at 0.
public struct SyncCountTag: View {
    private let count: Int
    private let isPaused: Bool
    private let action: () -> Void

    public init(count: Int, isPaused: Bool, action: @escaping () -> Void) {
        self.count = count
        self.isPaused = isPaused
        self.action = action
    }

    public var body: some View {
        if count > 0 {
            Button(action: action) {
                Tag(
                    isPaused ? tr("syn_badge_paused") : tr("syn_badge_total", ["n": String(count)]),
                    icon: isPaused ? Icon.offline : Icon.sync,
                    style: .onBand
                )
            }
            .buttonStyle(.plain)
            .frame(minHeight: TouchTarget.minimum)
        }
    }
}

#Preview("Sync badges") {
    VStack(spacing: Spacing.md) {
        SyncBadge(state: .pending)
        SyncBadge(state: .rejected)
        SyncBadge(state: .synced, showsSynced: true)
        HStack { SyncCountTag(count: 2, isPaused: false) {}; SyncCountTag(count: 3, isPaused: true) {} }
            .padding().background(AppColor.primary)
    }
    .padding()
}
