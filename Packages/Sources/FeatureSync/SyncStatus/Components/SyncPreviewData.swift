import CoreModel
import Foundation
import Sync

enum SyncPreviewData {
    static let dalat = SyncStatusUiState.TripBlock(
        sync: TripSyncState(tripId: TripID("trip-dalat"), items: [
            SyncItem(id: MutationID("op-1"), tripId: TripID("trip-dalat"), entity: .expense, entityId: "e1", label: "Chợ đêm",
                     operation: .create, status: .rejected, clientAt: Date(), rejectReason: .tripLocked),
            SyncItem(id: MutationID("op-2"), tripId: TripID("trip-dalat"), entity: .expense, entityId: "e2",
                     label: "Taxi về khách sạn với một cái tên rất dài để thử xuống dòng", operation: .create, status: .queued,
                     clientAt: Date()),
            SyncItem(id: MutationID("op-3"), tripId: TripID("trip-dalat"), entity: .place, entityId: "p1", label: "Cafe",
                     operation: .update, status: .queued, clientAt: Date()),
        ]),
        title: "Đà Lạt cuối tuần", icon: .plane, color: .blue
    )
    static let phuQuoc = SyncStatusUiState.TripBlock(
        sync: TripSyncState(tripId: TripID("trip-phuquoc"), items: [
            SyncItem(id: MutationID("op-4"), tripId: TripID("trip-phuquoc"), entity: .tripFavorite, entityId: "t",
                     label: "Phú Quốc", operation: .update, status: .queued, clientAt: Date()),
        ]),
        title: "Phú Quốc", icon: .beach, color: .orange
    )

    static let content = SyncStatusUiState(isLoading: false, blocks: [dalat, phuQuoc])
    static let offline = SyncStatusUiState(isLoading: false, isOnline: false, blocks: [dalat])
    static let empty = SyncStatusUiState(isLoading: false)
    static let loading = SyncStatusUiState()
}
