import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI

/// Top of the tab: "Kết thúc hành trình" (Owner) or the settling / settled card with CSV export.
struct TripStatusCards: View {
    let state: ExpenseTabUiState
    let onIntent: (ExpenseTabIntent) -> Void

    var body: some View {
        if state.canEndTrip {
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
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Button(action: action) {
                PromptCard(icon: Icon.flag, title: tr("ext_end_trip"), message: tr("ext_end_trip_hint")) {
                    if isEnding { ProgressView().frame(maxWidth: .infinity) }
                }
            }
            .buttonStyle(.plain)
            .disabled(!isOnline || isEnding)
            .opacity(isOnline ? 1 : 0.4)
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
        PromptCard(
            icon: isSettled ? Icon.checkCircle : Icon.lock,
            title: tr(isSettled ? "ext_settled_title" : "ext_settling_title"),
            message: isSettled ? nil : tr("ext_settling_progress", ["x": String(paid), "y": String(total)])
        ) {
            if !isSettled && total > 0 {
                Meter(numerator: Int64(paid), denominator: Int64(total))
                Label(tr("ext_settling_hint"), systemImage: Icon.info)
                    .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
            if let csv {
                ShareLink(item: csv, preview: SharePreview(csv.fileName)) {
                    Label(tr("ext_export_csv"), systemImage: Icon.download)
                        .typeStyle(.label)
                        .padding(.horizontal, Spacing.md)
                        .frame(minHeight: TouchTarget.minimum)
                        .foregroundStyle(AppColor.onPrimaryContainer)
                        .background(AppColor.primaryContainer, in: RoundedRectangle(cornerRadius: Radius.icon))
                }
                if csv.unsyncedCount > 0 {
                    Text(tr("csv_info_unsynced", ["n": String(csv.unsyncedCount)]))
                        .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
            }
        }
    }
}
