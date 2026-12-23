import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import Sync

/// One trip of SCR-025: header, "đồng bộ đang dừng" banner, "Bị từ chối" then "Chờ đồng bộ" (send order).
struct TripSyncBlock: View {
    let block: SyncStatusUiState.TripBlock
    let isOnline: Bool
    let discardingId: MutationID?
    let onIntent: (SyncStatusIntent) -> Void
    let onBannerTap: (MutationID) -> Void

    var body: some View {
        Card {
            HStack(spacing: Spacing.md) {
                TripIconBadge(icon: block.icon, color: block.color)
                Text(block.title ?? "").typeStyle(.titleSmall).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                Text(tr("syn_item_count", ["n": String(block.sync.items.count)]))
                    .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if let blocking = block.sync.blockingItem {
                // wireframe SCR-025: tonal `.banner` with the warning triangle (the red E5 banner is for the trip tabs).
                Banner(SyncText.pausedBanner(blocking), icon: Icon.warning) { onBannerTap(blocking.id) }
            }
            if !block.sync.rejected.isEmpty {
                SectionHeader(tr("syn_section_rejected", ["n": String(block.sync.rejected.count)]))
                ForEach(block.sync.rejected) { item in
                    RejectedItemRow(item: item, isOnline: isOnline, isDiscarding: discardingId == item.id, onIntent: onIntent)
                        .id(item.id)
                }
            }
            if !block.sync.pending.isEmpty {
                SectionHeader(tr("syn_section_pending", ["n": String(block.sync.pending.count)]))
                ForEach(block.sync.pending) { item in PendingItemRow(item: item) }
            }
        }
    }
}

private struct RejectedItemRow: View {
    let item: SyncItem
    let isOnline: Bool
    let isDiscarding: Bool
    let onIntent: (SyncStatusIntent) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            IconTile(SyncText.icon(item.entity), tint: AppColor.error)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(SyncText.title(item)).typeStyle(.bodyMedium).lineLimit(2)
                HStack(spacing: Spacing.xs) {
                    SyncBadge(.rejected)
                    Text(SyncText.reason(item)).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
                HStack(spacing: Spacing.sm) {
                    if item.canEdit {
                        SmallButton(tr("syn_edit"), kind: .secondary) { onIntent(.editTapped(item)) }
                    }
                    if item.canResend {
                        SmallButton(tr("syn_resend"), kind: .secondary) { onIntent(.resendTapped(item)) }
                    }
                    // A chat message is only dropped from the device: no network needed (SCR-025 FR-11).
                    SmallButton(tr("syn_discard")) { onIntent(.discardTapped(item)) }
                        .disabled((!isOnline && item.entity != .chatMessage) || isDiscarding)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Spacing.xs)
    }
}

private struct PendingItemRow: View {
    let item: SyncItem

    var body: some View {
        HStack(spacing: Spacing.md) {
            IconTile(SyncText.icon(item.entity))
            VStack(alignment: .leading, spacing: 2) {
                Text(SyncText.title(item)).typeStyle(.bodyMedium).lineLimit(1)
                IconMetaLine([.init(icon: Icon.clock, text: tr("syn_status_pending"))])
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: TouchTarget.row)
        .accessibilityElement(children: .combine)
    }
}
