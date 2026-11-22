import CoreModel
import DesignSystem
import Foundation
import Sync
import SwiftUI

enum TripDetailPreviewData {
    static let owner = TripDetailUiState(
        tripId: PreviewSamples.dalat.id, isLoading: false, trip: PreviewSamples.dalat, selectedTab: .expenses,
        pendingJoinCount: 2, sync: TripSyncState(tripId: PreviewSamples.dalat.id, items: [item(.queued)]),
        isCreatedDialogVisible: false
    )

    static let pastEnd: TripDetailUiState = {
        var state = owner
        var trip = PreviewSamples.trip("dalat", "Đà Lạt cuối tuần", start: -4, end: -2)
        trip.status = .ongoing
        state.trip = trip
        state.sync = TripSyncState(tripId: trip.id, items: [item(.rejected), item(.queued)])
        return state
    }()

    static let archived = TripDetailUiState(
        tripId: PreviewSamples.sapa.id, isLoading: false, trip: PreviewSamples.sapa, selectedTab: .expenses,
        isCreatedDialogVisible: false
    )

    static let created = TripDetailUiState(
        tripId: PreviewSamples.phuQuoc.id, isLoading: false, trip: PreviewSamples.trip("new", "Đà Lạt cuối tuần", status: .planning),
        selectedTab: .expenses, isCreatedDialogVisible: true
    )

    static let error = TripDetailUiState(
        tripId: PreviewSamples.dalat.id, isLoading: false, loadError: tr("trd_err_load_offline"), selectedTab: .expenses,
        isCreatedDialogVisible: false
    )

    static let loading = TripDetailUiState(tripId: PreviewSamples.dalat.id, selectedTab: .expenses, isCreatedDialogVisible: false)

    static var tabPlaceholder: some View { Color.clear }

    private static func item(_ status: SyncItem.Status) -> SyncItem {
        SyncItem(
            id: .make(), tripId: PreviewSamples.dalat.id, entity: .expense, entityId: UUID().uuidString, label: "Chợ đêm",
            operation: .create, status: status, clientAt: Date(), rejectReason: status == .rejected ? .tripLocked : nil
        )
    }
}
