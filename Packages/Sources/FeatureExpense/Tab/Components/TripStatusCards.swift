import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI

/// Top of the tab: "Kết thúc hành trình" (Owner) or the settling / settled card with CSV export.
struct TripStatusCards: View {
    let state: ExpenseTabUiState
    let onIntent: (ExpenseTabIntent) -> Void
    @Environment(\.tripPastEndPromptVisible) private var pastEndPromptVisible

    var body: some View {
        if state.canEndTrip && !pastEndPromptVisible {
            EndTripCard(isOnline: state.isOnline, isEnding: state.isEnding) { onIntent(.endTripTapped) }
        } else if let trip = state.trip, trip.status == .settling || trip.status == .settled {
            SettlementProgressCard(
                isSettled: trip.status == .settled,
                paid: state.balances?.paidCount ?? 0,
                total: state.balances?.plan.count ?? 0,
                csv: state.csv
            )
        }
    }
}

private struct EndTripCard: View {
    let isOnline: Bool
    let isEnding: Bool
    let action: () -> Void

    var body: some View {
        // DESIGN "card hi": highlighted card, icon tile + title / hint, chevron → confirmation dialog.
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Button(action: action) {
                Card(style: .highlight) {
                    HStack(spacing: Spacing.md) {
                        IconTile(Icon.flag)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("ext_end_trip")).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                            Text(tr("ext_end_trip_hint")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if isEnding {
                            ProgressView()
                        } else {
                            Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconSmall))
                                .foregroundStyle(AppColor.onSurfaceVariant)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(!isOnline || isEnding)
            .opacity(isOnline ? 1 : 0.38)
            .accessibilityElement(children: .combine)
            if !isOnline { OfflineNote(tr("ext_end_need_network")) }
        }
    }
}

private struct SettlementProgressCard: View {
    let isSettled: Bool
    let paid: Int
    let total: Int
    let csv: CsvFile?

    var body: some View {
        Card(style: .highlight) {
            HStack(spacing: Spacing.md) {
                IconTile(isSettled ? Icon.checkCircle : Icon.lock)
                Text(tr(isSettled ? "ext_settled_title" : "ext_settling_title")).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
            }
            .accessibilityElement(children: .combine)
            if !isSettled && total > 0 {
                Text(tr("ext_settling_progress", ["x": String(paid), "y": String(total)]))
                    .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                Meter(numerator: Int64(paid), denominator: Int64(total))
                IconMetaLine([.init(icon: Icon.info, text: tr("ext_settling_hint"))])
            }
            if let csv {
                HStack {
                    if csv.unsyncedCount > 0 {
                        Text(tr("csv_info_unsynced", ["n": String(csv.unsyncedCount)]))
                            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                    Spacer(minLength: Spacing.sm)
                    ShareLink(item: csv, preview: SharePreview(csv.fileName)) {
                        Label(tr("ext_export_csv"), systemImage: Icon.download)
                            .typeStyle(.labelLarge)
                            .padding(.horizontal, Spacing.md)
                            .frame(minHeight: ComponentSize.buttonExtraSmall)
                            // wireframe `.btn.sm` (outlined).
                            .foregroundStyle(AppColor.primary)
                            .overlay(Capsule().strokeBorder(AppColor.outlineVariant, lineWidth: 1))
                            .frame(minHeight: TouchTarget.minimum)
                    }
                }
            }
        }
    }
}
