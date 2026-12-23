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

    /// wireframe `.tl.v2`: 44pt per hour, 40pt hour gutter.
    private let hourHeight: CGFloat = 44
    private let gutter: CGFloat = 40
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
            // A "Chưa xếp giờ" pill dropped on the axis starts where it lands, rounded to 5 minutes.
            .dropDestination(for: String.self) { ids, location in
                guard canEdit, let id = ids.first else { return false }
                let minute = startHour * 60 + Int((location.y / pointsPerMinute).rounded())
                onIntent(.dropOnAxis(PlaceID(id), minute: min(max((minute + 2) / 5 * 5, 0), 1435)))
                return true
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
                    .typeStyle(.labelSmall)
                    .foregroundStyle(AppColor.onSurfaceVariant)  // outline was 4.0:1 on the surface
                    .fixedSize()  // one line: 12pt "07:00" may run into the 8pt gap rather than wrap
                    .frame(width: gutter - Spacing.sm, alignment: .leading)
                DashedRule().stroke(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(height: 1)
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
                HStack(spacing: 0) {
                    Text(label)
                        .typeStyle(.labelSmall)
                        .foregroundStyle(AppColor.onError)
                        .padding(.horizontal, 5)
                        .background(AppColor.error, in: RoundedRectangle(cornerRadius: 6))
                        .frame(width: gutter, alignment: .leading)
                    Circle().fill(AppColor.error).frame(width: 8, height: 8)
                    Rectangle().fill(AppColor.error).frame(height: 2)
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

/// Horizontal dashed hour line.
private struct DashedRule: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// Narrow "+n mục" block over the overlapping range: secondary-container, outline-variant ring, 12pt corners.
private struct OverflowBlockView: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(tr("iti_overlap_more", ["n": String(count)])).typeStyle(.titleMedium)
                Text(tr("iti_more_items")).typeStyle(.labelSmall)
            }
            .foregroundStyle(AppColor.onSecondaryContainer)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColor.secondaryContainer, in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay(RoundedRectangle(cornerRadius: Radius.md).strokeBorder(AppColor.outlineVariant, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("iti_overflow_a11y", ["n": String(count)]))
    }
}
