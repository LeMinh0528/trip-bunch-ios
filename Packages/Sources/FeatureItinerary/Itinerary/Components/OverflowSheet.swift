import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Full-height list of every item of an overlapping range ("18:00 – 21:00 · 5 mục trùng giờ · Ngày 1").
struct OverflowSheet: View {
    let selection: OverflowSelection
    let currency: CurrencyCode
    let canEdit: Bool
    let placeTotal: (Place) -> Int64?
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        let overflow = selection.overflow
        SheetScaffold(
            tr("iti_overlap_title", ["start": DateText.clock(minutes: overflow.start), "end": DateText.clock(minutes: overflow.end)]),
            subtitle: tr("iti_overlap_subtitle", ["n": String(overflow.places.count), "k": String(selection.dayIndex)]),
            onClose: { onIntent(.dismissOverflow) }
        ) {
            GroupedSection {
                ForEach(Array(overflow.places.enumerated()), id: \.offset) { index, item in
                    row(number: item.number, place: item.place)
                    if index < overflow.places.count - 1 { RowDivider() }
                }
            }
        }
        .fullHeightSheet()
    }

    private func row(number: Int, place: Place) -> some View {
        let start = place.startMinute ?? 0
        let detail: String = if let total = placeTotal(place), total > 0 {
            ItineraryText.money(total, currency)
        } else {
            place.durationMinutes.map(ItineraryText.duration) ?? tr("iti_no_duration")
        }
        return Button { onIntent(.openPlace(place.id)) } label: {
            HStack(spacing: Spacing.md) {
                VStack(spacing: 0) {
                    Text(DateText.clock(minutes: start)).typeStyle(.label)
                    Text(DateText.clock(minutes: min(start + (place.durationMinutes ?? 0), 1440))).typeStyle(.micro)
                        .foregroundStyle(AppColor.onSurfaceMuted)
                }
                CategoryThumb(place.category)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("iti_place_numbered", ["number": String(number), "name": place.name])).typeStyle(.bodyStrong)
                    Text(ItineraryText.dot(place.category.label, detail)).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
                Spacer(minLength: 0)
                Image(systemName: Icon.chevronRight).foregroundStyle(AppColor.onSurfaceMuted)
            }
            .foregroundStyle(AppColor.onSurface)
            .frame(minHeight: TouchTarget.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { if canEdit { PlaceMenuItems(placeId: place.id, hasTime: true, onIntent: onIntent) } }
    }
}
