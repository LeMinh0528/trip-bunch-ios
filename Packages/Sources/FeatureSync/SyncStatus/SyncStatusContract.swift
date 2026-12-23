import CoreModel
import Sync

struct SyncStatusUiState: Equatable {
    /// One block per trip with unsynced items; paused trips first (order of `SyncState`).
    struct TripBlock: Equatable, Identifiable {
        let sync: TripSyncState
        /// nil when the trip is no longer on this device (member removed): only "Huỷ" makes sense then.
        let title: String?
        let icon: TripIconKey
        let color: TripColorKey
        var id: TripID { sync.tripId }
    }

    var isLoading = true
    var isOnline = true
    var focusTrip: TripID?
    var blocks: [TripBlock] = []
    /// Item waiting for the "Huỷ" confirmation.
    var pendingDiscard: SyncItem?
    var discardingId: MutationID?
}

enum SyncStatusIntent {
    case editTapped(SyncItem)
    case resendTapped(SyncItem)
    case discardTapped(SyncItem)
    case discardConfirmed
    case discardCancelled
}

enum SyncStatusUiEffect: Sendable {
    case edit(SyncItem)
    case error(String)
}
