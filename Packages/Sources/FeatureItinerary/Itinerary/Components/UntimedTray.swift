import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// "Chưa xếp giờ" tray above the hour axis (all-day style). No numbers. The Owner drags a pill onto the axis to set
/// its start (`DayTimelineView` drop); long-press "Đặt giờ…" does the same for VoiceOver.
struct UntimedTray: View {
    let places: [Place]
    let canEdit: Bool
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(tr("iti_untimed_group")).sectionTitleStyle().accessibilityAddTraits(.isHeader)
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
                .modifier(DraggablePlace(id: place.id, isEnabled: canEdit))
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, Spacing.sm)
        .padding(.bottom, 10)
        .overlay(RoundedRectangle(cornerRadius: Radius.md).strokeBorder(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
    }
}

/// Drag payload: the place id string, read back by the hour axis.
private struct DraggablePlace: ViewModifier {
    let id: PlaceID
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled { content.draggable(id.rawValue) } else { content }
    }
}
