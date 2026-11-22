import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// One place on the hour axis. Full layout alone in its row; "{n} · {name}" in 2 columns; start time only in 3.
struct TimelineBlockView: View {
    let block: DayTimeline.Block
    let total: Int64?
    let currency: CurrencyCode

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if block.columnCount >= 3 {
                Text(DateText.clock(minutes: block.start)).typeStyle(.micro)
                Text(String(block.number)).typeStyle(.label)
            } else if block.columnCount == 2 {
                Text(numbered).typeStyle(.label).lineLimit(2)
                Text(timeRange).typeStyle(.micro)
            } else {
                HStack(alignment: .top, spacing: Spacing.sm) {
                    numberedThumb
                    VStack(alignment: .leading, spacing: 2) {
                        Text(block.place.name).typeStyle(.label).lineLimit(2)
                        Text(timeRange).typeStyle(.micro)
                        if let total, total > 0 { Text(ItineraryText.money(total, currency)).typeStyle(.micro) }
                        flags
                    }
                }
            }
        }
        .foregroundStyle(block.timeState == .past ? AppColor.onSurfaceMuted : AppColor.onSurface)
        .padding(Spacing.xs + 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(block.timeState == .past ? AppColor.outline : AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.sm))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.sm)
                .stroke(block.timeState == .live ? AppColor.primary : AppColor.primaryContainer, lineWidth: block.timeState == .live ? 2 : 1)
        }
        .clipped()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(stateLabel)
        .accessibilityAddTraits(.isButton)
    }

    private var numbered: String { tr("iti_place_numbered", ["number": String(block.number), "name": block.place.name]) }

    private var timeRange: String {
        tr("common_date_range", ["start": DateText.clock(minutes: block.start), "end": DateText.clock(minutes: min(block.end, 24 * 60))])
    }

    private var numberedThumb: some View {
        CategoryThumb(block.place.category)
            .overlay(alignment: .topTrailing) {
                Text(String(block.number))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(AppColor.onPrimary)
                    .frame(minWidth: 16, minHeight: 16)
                    .background(AppColor.primary, in: Circle())
                    .offset(x: 4, y: -4)
            }
    }

    @ViewBuilder private var flags: some View {
        if block.durationMissing { Text(tr("iti_no_duration")).typeStyle(.micro).foregroundStyle(AppColor.onSurfaceMuted) }
        if block.crossesMidnight { Text(tr("iti_past_midnight")).typeStyle(.micro).foregroundStyle(AppColor.onSurfaceMuted) }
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

#Preview("Blocks") {
    let overview = PreviewData.overview(status: .ongoing)
    VStack {
        ForEach(overview.days[1].timeline.blocks) { block in
            TimelineBlockView(block: block, total: 300_000, currency: .vnd).frame(height: 90)
        }
    }
    .padding()
    .background(AppColor.background)
}
