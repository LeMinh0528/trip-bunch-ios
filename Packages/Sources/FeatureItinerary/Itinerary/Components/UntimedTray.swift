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
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(tr("iti_untimed_group")).typeStyle(.titleSmall).foregroundStyle(AppColor.primary).accessibilityAddTraits(.isHeader)
                Spacer()
                if canEdit { Text(tr("iti_untimed_hint")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
            }
            ForEach(places) { place in
                Button { onIntent(.openPlace(place.id)) } label: {
                    HStack(spacing: 6) {
                        if canEdit { Image(systemName: Icon.grip).font(.system(size: ComponentSize.iconMeta)).foregroundStyle(AppColor.outline) }
                        Image(systemName: place.category.symbol).font(.system(size: ComponentSize.iconMeta)).foregroundStyle(place.category.hue.on)
                        Text(place.name).typeStyle(.labelMedium).lineLimit(1)
                        if place.syncStatus != .synced { SyncBadge(place.syncStatus) }
                    }
                    // wireframe `.pill`: hugs its label, 6/10/6/6 padding, 8pt corners; the 44pt touch area stays.
                    .foregroundStyle(AppColor.onSurface)
                    .padding(.vertical, 6)
                    .padding(.leading, 6)
                    .padding(.trailing, 10)
                    .background(AppColor.card, in: RoundedRectangle(cornerRadius: Radius.sm))
                    .panelShadow(cornerRadius: Radius.sm)
                    .frame(minHeight: TouchTarget.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if canEdit { PlaceMenuItems(placeId: place.id, hasTime: false, onIntent: onIntent) }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, Spacing.sm)
        .padding(.bottom, 10)
        .overlay(RoundedRectangle(cornerRadius: Radius.md).strokeBorder(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
    }
}
