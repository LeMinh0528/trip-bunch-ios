import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Full-height list of places: every item of an overlapping range ("18:00 – 21:00 · 5 mục trùng giờ · Ngày 1"),
/// or a whole day tapped in "Toàn chuyến" (FR-39: timed by start, then "Chưa xếp giờ", + "Xem trên trục giờ").
struct PlaceListSheet: View {
    let title: String
    let subtitle: String
    let timed: [(number: Int, place: Place)]
    var untimed: [Place] = []
    let currency: CurrencyCode
    let canEdit: Bool
    let placeTotal: (Place) -> Int64?
    let onClose: () -> Void
    var onOpenTimeline: (() -> Void)?
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        SheetScaffold(title, subtitle: subtitle, onClose: onClose) {
            if timed.isEmpty && untimed.isEmpty {
                Text(tr("iti_empty_title")).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
                    .frame(maxWidth: .infinity).padding(.vertical, Spacing.xl)
            }
            if !timed.isEmpty {
                GroupedSection(isFlat: true) {
                    ForEach(Array(timed.enumerated()), id: \.offset) { index, item in
                        row(number: item.number, place: item.place)
                        if index < timed.count - 1 { RowDivider() }
                    }
                }
            }
            if !untimed.isEmpty {
                SectionHeader(tr("iti_untimed_group"))
                GroupedSection(isFlat: true) {
                    ForEach(Array(untimed.enumerated()), id: \.offset) { index, place in
                        row(number: nil, place: place)
                        if index < untimed.count - 1 { RowDivider() }
                    }
                }
            }
        } footer: {
            if let onOpenTimeline {
                StickyFooter { GhostButton(tr("iti_day_sheet_open_timeline"), icon: Icon.clock, action: onOpenTimeline) }
            }
        }
        .fullHeightSheet()
    }

    /// `number == nil`: untimed row, "—" and no number.
    private func row(number: Int?, place: Place) -> some View {
        let detail: String = if let total = placeTotal(place), total > 0 {
            ItineraryText.money(total, currency)
        } else {
            place.durationMinutes.map(ItineraryText.duration) ?? tr("iti_no_duration")
        }
        return Button { onIntent(.openPlace(place.id)) } label: {
            HStack(spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: 0) {
                    if let start = place.startMinute, number != nil {
                        Text(DateText.clock(minutes: start)).typeStyle(.labelMedium)
                        Text(DateText.clock(minutes: min(start + (place.durationMinutes ?? 0), 1440))).typeStyle(.labelSmall)
                            .foregroundStyle(AppColor.onSurfaceVariant)
                    } else {
                        Text(tr("iti_untimed_mark")).typeStyle(.labelMedium)
                    }
                }
                .frame(width: 44, alignment: .leading)
                CategoryThumb(place.category, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(number.map { tr("iti_place_numbered", ["number": String($0), "name": place.name]) } ?? place.name)
                        .typeStyle(.titleSmall).lineLimit(1)
                    Text(ItineraryText.dot(place.category.label, detail)).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
                Spacer(minLength: 0)
                Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconChip)).foregroundStyle(AppColor.onSurfaceVariant)
            }
            .foregroundStyle(AppColor.onSurface)
            .frame(minHeight: ComponentSize.listItemTwoLine)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { if canEdit { PlaceMenuItems(placeId: place.id, hasTime: number != nil, onIntent: onIntent) } }
    }
}

extension PlaceListSheet {
    /// Every timed place of a day with its timeline number (blocks + those folded into "+n"), by start.
    static func timed(_ timeline: DayTimeline) -> [(number: Int, place: Place)] {
        var seen = Set<PlaceID>()
        return (timeline.blocks.map { (number: $0.number, place: $0.place) } + timeline.overflows.flatMap(\.places))
            .filter { seen.insert($0.place.id).inserted }
            .sorted { $0.number < $1.number }
    }
}
