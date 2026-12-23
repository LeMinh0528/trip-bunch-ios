import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// One place on the hour axis (wireframe 04 "tl v2"): white 12pt card with a 3pt primary bar on the left, a 28pt
/// category tile carrying the order number, name 12/500, time, cost. Past: tray colour with an outline-variant ring;
/// live: 2pt primary ring. Full layout alone in its row; "{n} · {name}" in 2 columns; start time only in 3.
struct TimelineBlockView: View {
    let block: DayTimeline.Block
    let total: Int64?
    let currency: CurrencyCode

    private var isPast: Bool { block.timeState == .past }
    /// 44pt/hour: under 90 min only name + time fit (tighter padding, no cost); under 50 min one line.
    private var isShort: Bool { block.end - block.start < 90 }
    private var isTiny: Bool { block.end - block.start < 50 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md)
        VStack(alignment: .leading, spacing: 2) {
            if isTiny && block.columnCount < 3 {
                Text("\(numbered) · \(DateText.clock(minutes: block.start))")
                    .typeStyle(.labelMedium).foregroundStyle(titleColor).lineLimit(1)
            } else if isShort && block.columnCount < 3 {
                HStack(alignment: .top, spacing: Spacing.sm) {
                    if block.columnCount == 1 { numberedTile }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(block.columnCount == 2 ? numbered : block.place.name)
                            .typeStyle(.labelMedium).foregroundStyle(titleColor).lineLimit(1)
                        Text(timeRange).typeStyle(.labelSmall)
                    }
                }
            } else if block.columnCount >= 3 {
                Text(DateText.clock(minutes: block.start)).typeStyle(.labelSmall)
                Text(String(block.number)).typeStyle(.labelLarge).foregroundStyle(titleColor)
            } else if block.columnCount == 2 {
                Text(numbered).typeStyle(.labelMedium).foregroundStyle(titleColor).lineLimit(2)
                Text(timeRange).typeStyle(.labelSmall)
            } else {
                HStack(alignment: .top, spacing: Spacing.sm) {
                    numberedTile
                    VStack(alignment: .leading, spacing: 1) {
                        Text(block.place.name).typeStyle(.labelMedium).foregroundStyle(titleColor).lineLimit(1)
                        Text(timeRange).typeStyle(.labelSmall)
                        if let total, total > 0 {
                            Text(ItineraryText.money(total, currency)).typeStyle(.labelSmall).foregroundStyle(titleColor)
                        }
                        flags
                    }
                }
            }
        }
        .foregroundStyle(AppColor.onSurfaceVariant)
        .padding(.vertical, isShort ? 3 : 7)
        .padding(.leading, 10)
        .padding(.trailing, Spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(isPast ? AppColor.contentTray : AppColor.card)
        .overlay(alignment: .leading) {
            Rectangle().fill(isPast ? AppColor.outline : AppColor.primary).frame(width: 3)
        }
        .clipShape(shape)
        .overlay {
            if block.timeState == .live {
                shape.strokeBorder(AppColor.primary, lineWidth: 2)
            } else if isPast {
                shape.strokeBorder(AppColor.outlineVariant, lineWidth: 1)
            }
        }
        .modifier(BlockShadow(enabled: !isPast))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(stateLabel)
        .accessibilityAddTraits(.isButton)
    }

    private var titleColor: Color { isPast ? AppColor.onSurfaceVariant : AppColor.onSurface }

    private var numbered: String { tr("iti_place_numbered", ["number": String(block.number), "name": block.place.name]) }

    private var timeRange: String {
        tr("common_date_range", ["start": DateText.clock(minutes: block.start), "end": DateText.clock(minutes: min(block.end, 24 * 60))])
    }

    /// 28pt tile (8pt corners) in the category hue, the order number in a primary badge bottom-right.
    private var numberedTile: some View {
        let hue = block.place.category.hue
        return Image(systemName: block.place.category.symbol)
            .font(.system(size: ComponentSize.iconChip))
            .foregroundStyle(isPast ? AppColor.onSurfaceVariant : hue.on)
            .frame(width: 28, height: 28)
            .background(isPast ? AppColor.outlineVariant : hue.container, in: RoundedRectangle(cornerRadius: Radius.sm))
            .overlay(alignment: .bottomTrailing) {
                Text(String(block.number))
                    .typeStyle(.labelSmall)
                    .foregroundStyle(AppColor.onPrimary)
                    .padding(.horizontal, 3)
                    .frame(minWidth: 15, minHeight: 15)
                    .background(isPast ? AppColor.onSurfaceVariant : AppColor.primary, in: Capsule())  // white on outline was 4.3:1
                    .offset(x: 4, y: 4)
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder private var flags: some View {
        if block.durationMissing { Text(tr("iti_no_duration")).typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant) }
        if block.crossesMidnight { Text(tr("iti_past_midnight")).typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant) }
        if block.place.syncStatus != .synced { SyncBadge(block.place.syncStatus) }
    }

    private var stateLabel: String {
        switch block.timeState {
        case .past: tr("iti_block_past_a11y")
        case .live: tr("iti_block_live_a11y")
        case .none: ""
        }
    }
}

private struct BlockShadow: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View { if enabled { content.panelShadow() } else { content } }
}

#Preview("Blocks") {
    let overview = PreviewData.overview(status: .ongoing)
    VStack {
        ForEach(overview.days[1].timeline.blocks) { block in
            TimelineBlockView(block: block, total: 300_000, currency: .vnd).frame(height: 90)
        }
    }
    .padding()
    .background(AppColor.contentTray)
}
