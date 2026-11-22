import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// "Chưa xếp giờ" tray above the hour axis (all-day style). No numbers.
/// ponytail: drag onto the axis / reorder is replaced by the long-press "Đặt giờ…" menu; add drag & drop later.
struct UntimedTray: View {
    let places: [Place]
    let canEdit: Bool
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        Card(style: .soft, padding: Spacing.md) {
            SectionHeader(tr("iti_untimed_group")) {
                if canEdit { Text(tr("iti_untimed_hint")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
            }
            ForEach(places) { place in
                Button { onIntent(.openPlace(place.id)) } label: {
                    HStack(spacing: Spacing.sm) {
                        if canEdit { Image(systemName: Icon.grip).foregroundStyle(AppColor.onSurfaceMuted) }
                        Image(systemName: place.category.symbol).foregroundStyle(AppColor.onPrimaryContainer)
                        Text(place.name).typeStyle(.body).lineLimit(1)
                        Spacer(minLength: 0)
                        if place.syncStatus != .synced { SyncBadge(place.syncStatus) }
                    }
                    .foregroundStyle(AppColor.onSurface)
                    .padding(.horizontal, Spacing.md)
                    .frame(minHeight: TouchTarget.minimum)
                    .background(AppColor.surface, in: Capsule())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if canEdit { PlaceMenuItems(placeId: place.id, hasTime: false, onIntent: onIntent) }
                }
            }
        }
    }
}
