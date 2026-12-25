import CoreModel
import DesignSystem
import Foundation
import Sync
import TripDomain

struct TripDetailUiState: Equatable {
    var tripId: TripID
    var isLoading = true
    var loadError: String?
    var trip: Trip?
    var selectedTab: TripTab
    /// Owner only (FR-MEM-17).
    var pendingJoinCount = 0
    var sync: TripSyncState?
    var isOnline = true
    var isCreatedDialogVisible: Bool
    var isInviteVisible = false
    var isQrVisible = false
    var isEndConfirmVisible = false
    var isEnding = false
    /// SCR-019 shown over the tabs (TRD-07).
    var isChatOpen = false
    /// Red dot on the chat button: the trip chat has messages newer than the last time this user opened it.
    var hasUnreadChat = false
    /// "Để sau" hides the past-end prompt until the next day.
    var pastEndDismissedOn: LocalDate?
    var now = Date()

    var syncCount: Int { sync?.items.count ?? 0 }
    var isSyncPaused: Bool { sync?.isPaused ?? false }

    var showsPastEndPrompt: Bool {
        guard let trip, trip.isOwner, trip.status == .ongoing, trip.isPastEndDate(now: now) else { return false }
        return pastEndDismissedOn != trip.today(now: now)
    }

    /// Edit visible to the Owner only; disabled with a reason when archived / settled.
    var editDisabledReason: String? {
        guard let trip else { return nil }
        if trip.isArchived { return tr("trd_edit_archived") }
        if trip.status == .settled { return tr("trd_edit_settled") }
        return nil
    }

    var canShare: Bool { trip.map { !$0.isArchived } ?? false }
    var showsChatButton: Bool { trip?.isChatOpen ?? false }

    /// "{n} khoản chi" of the sync-paused banner.
    var pausedItemsText: String? {
        guard let sync, let blocking = sync.blockingItem else { return nil }
        let entity = switch blocking.entity {
        case .expense: tr("syn_entity_expense")
        case .place: tr("syn_entity_place")
        case .placeVote: tr("syn_entity_place_vote")
        case .tripFavorite: tr("syn_entity_trip_favorite")
        case .chatMessage: tr("syn_entity_chat_message")
        case .prepItem: tr("syn_entity_prep_item")
        }
        return tr("trd_sync_paused_items", ["n": String(sync.rejected.count), "entity": entity])
    }
}

enum TripDetailIntent {
    case back
    case selectTab(TripTab)
    case toggleFavorite
    case shareTapped
    case showQr
    case closeInvite
    case closeQr
    case linkCopied
    case editTapped
    case historyTapped
    case settingsTapped
    case syncTapped
    case endTripTapped
    case confirmEnd
    case cancelEnd
    case dismissPastEnd
    case dismissCreatedDialog
    case createdShareTapped
    case retry
    case openChat
    case chatExit(TripChatExit)
}

enum TripDetailDestination: Sendable {
    case back, edit, history, settings, syncStatus, removed
}

enum TripDetailUiEffect: Sendable {
    case navigate(TripDetailDestination)
    case message(String, isError: Bool)
    /// E3 of "Kết thúc hành trình", always with "Thử lại".
    case endFailed(String)
    /// E4 rule snackbar (INVALID_TRANSITION: the trip changed elsewhere).
    case rule(title: String, message: String)
}
