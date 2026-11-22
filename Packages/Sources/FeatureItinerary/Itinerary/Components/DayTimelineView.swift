import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Hour axis of one day (FR-MAP-12): blocks sized by duration in ≤ 3 columns, "+n" overflow blocks,
/// red "now" line when the trip is ongoing and the day is today. Owner taps an empty slot to add.
struct DayTimelineView: View {
    let plan: ItineraryOverview.DayPlan
    let showsNow: Bool
    let timeZone: TimeZone
    let canEdit: Bool
    let currency: CurrencyCode
    let placeTotal: (Place) -> Int64?
    let onIntent: (ItineraryIntent) -> Void

    private let hourHeight: CGFloat = 60
    private let gutter: CGFloat = 48
    private var pointsPerMinute: CGFloat { hourHeight / 60 }

    /// [min(07:00, earliest start), max(22:00, latest end)] in whole hours (SCR-005 §1.1).
    private var startHour: Int { min(7, (plan.timeline.blocks.map(\.start) + plan.timeline.overflows.map(\.start)).min().map { $0 / 60 } ?? 7) }
    private var endHour: Int {
        let latest = (plan.timeline.blocks.map(\.end) + plan.timeline.overflows.map(\.end)).max() ?? 0
        return min(24, max(22, (latest + 59) / 60))
    }

    var body: some View {
        let height = CGFloat(endHour - startHour) * hourHeight
        GeometryReader { proxy in
            let laneWidth = proxy.size.width - gutter
            ZStack(alignment: .topLeading) {
                hourGrid(width: proxy.size.width)
                Color.clear
                    .frame(width: laneWidth, height: height)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 1, coordinateSpace: .local) { location in
                        guard canEdit else { return }
                        onIntent(.tapSlot(minute: startHour * 60 + Int(location.y / pointsPerMinute)))
                    }
                    .offset(x: gutter)
                    .accessibilityHidden(true)
                ForEach(plan.timeline.blocks) { block in
                    let rect = blockRect(start: block.start, end: block.end, column: block.column,
                                      columns: block.columnCount, laneWidth: laneWidth)
                    TimelineBlockView(block: block, total: placeTotal(block.place), currency: currency)
                        .frame(width: rect.width, height: rect.height)
                        .onTapGesture { onIntent(.openPlace(block.place.id)) }
                        .contextMenu {
                            if canEdit { PlaceMenuItems(placeId: block.place.id, hasTime: true, onIntent: onIntent) }
                        }
                        .offset(x: rect.minX, y: rect.minY)
                }
                ForEach(plan.timeline.overflows) { overflow in
                    let rect = blockRect(start: overflow.start, end: overflow.end, column: TimelineLayout.maxColumns - 1,
                                      columns: TimelineLayout.maxColumns, laneWidth: laneWidth)
                    OverflowBlockView(count: overflow.overflowCount) { onIntent(.openOverflow(overflow)) }
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                }
                if showsNow { nowLine(width: proxy.size.width) }
            }
        }
        .frame(height: height)
    }

    private func blockRect(start: Int, end: Int, column: Int, columns: Int, laneWidth: CGFloat) -> CGRect {
        let columnWidth = laneWidth / CGFloat(max(columns, 1))
        let top = CGFloat(start - startHour * 60) * pointsPerMinute
        let bottom = CGFloat(min(end, 24 * 60) - startHour * 60) * pointsPerMinute
        return CGRect(x: gutter + CGFloat(column) * columnWidth, y: top, width: columnWidth - 4, height: max(28, bottom - top - 2))
    }

    private func hourGrid(width: CGFloat) -> some View {
        ForEach(startHour..<endHour, id: \.self) { hour in
            HStack(alignment: .top, spacing: Spacing.sm) {
                Text(DateText.clock(minutes: hour * 60))
                    .typeStyle(.micro)
                    .foregroundStyle(AppColor.onSurfaceMuted)
                    .frame(width: gutter - Spacing.sm, alignment: .leading)
                Rectangle().fill(AppColor.outline).frame(height: 1)
            }
            .frame(width: width, alignment: .topLeading)
            .offset(y: CGFloat(hour - startHour) * hourHeight)
            .accessibilityHidden(true)
        }
    }

    /// Updates every minute; time in the trip timezone.
    private func nowLine(width: CGFloat) -> some View {
        TimelineView(.everyMinute) { context in
            let minute = Self.minuteOfDay(context.date, timeZone: timeZone)
            let label = DateText.time(context.date, timeZone: timeZone)
            if minute >= startHour * 60 && minute <= endHour * 60 {
                HStack(spacing: Spacing.xs) {
                    Text(label).typeStyle(.micro).foregroundStyle(AppColor.negative).frame(width: gutter - Spacing.xs, alignment: .leading)
                    Circle().fill(AppColor.negative).frame(width: 6, height: 6)
                    Rectangle().fill(AppColor.negative).frame(height: 1.5)
                }
                .frame(width: width)
                .offset(y: CGFloat(minute - startHour * 60) * pointsPerMinute - 6)
                .accessibilityElement()
                .accessibilityLabel(tr("iti_now", ["time": label]))
            }
        }
    }

    static func minuteOfDay(_ date: Date, timeZone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}

/// Narrow "+n mục" block over the overlapping range.
private struct OverflowBlockView: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(tr("iti_overlap_more", ["n": String(count)])).typeStyle(.bodyStrong)
                Text(tr("iti_more_items")).typeStyle(.micro)
            }
            .foregroundStyle(AppColor.onPrimaryContainer)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColor.primaryContainer, in: RoundedRectangle(cornerRadius: Radius.sm))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("iti_overflow_a11y", ["n": String(count)]))
    }
}
