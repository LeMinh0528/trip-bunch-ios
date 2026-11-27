import CoreModel
import TripDomain

enum TripSettingsSheet: Identifiable, Equatable {
    /// nil currency = "Thêm tiền tệ".
    case fxRate(CurrencyCode?)
    case transferOwner
    case delete

    var id: String {
        switch self {
        case .fxRate(let code): "fx-\(code?.rawValue ?? "new")"
        case .transferOwner: "transfer"
        case .delete: "delete"
        }
    }
}

enum TripSettingsConfirm: Equatable {
    case transition(TripTransition)
    case archive
    case unarchive
    case leave
    case transfer(TripMember)
}

/// E4 explanation dialog.
struct TripSettingsExplain: Equatable {
    let title: String
    let message: String
    /// "Xem số dư của bạn" (leave refused because of a balance).
    var showsBalanceAction = false
    /// Header art (`dialog-*`): plain white dialog with the picture instead of the warning icon tile.
    var art: String?
}

struct TripSettingsUiState: Equatable {
    var tripId: TripID
    var isLoading = true
    var trip: Trip?
    var members: [TripMember] = []
    var rates: [FxRate] = []
    var isOnline = true
    var isSubmitting = false
    /// My expenses still in the outbox (warning before ending, FR-SYNC-09).
    var pendingExpenseCount = 0
    var sheet: TripSettingsSheet?
    var confirm: TripSettingsConfirm?
    var explain: TripSettingsExplain?
    var fxError: String?
    var deleteText = ""

    var isOwner: Bool { trip?.isOwner ?? false }
    var canAct: Bool { isOnline && !isSubmitting }
    var transitions: [TripTransition] { trip.map(ChangeTripStatusUseCase.available(for:)) ?? [] }
    var transferCandidates: [TripMember] { members.filter { !$0.isPlaceholder && $0.isActive && !$0.isMe } }
    var deleteMatches: Bool { trip.map { DeleteTripUseCase.confirmMatches(deleteText, title: $0.title) } ?? false }
}

enum TripSettingsIntent {
    case editTapped
    case transitionTapped(TripTransition)
    case archiveTapped
    case unarchiveTapped
    case leaveTapped
    case transferTapped
    case transferPicked(TripMember)
    case deleteTapped
    case deleteTextChanged(String)
    case confirmDelete
    case addRateTapped
    case editRateTapped(CurrencyCode)
    case saveRate(CurrencyCode, String)
    case confirm
    case cancelConfirm
    case dismissSheet
    case dismissExplain
    case viewMyBalance
    case back
}

enum TripSettingsUiEffect: Sendable {
    case editTrip
    case back
    case removed
    case myBalance(MemberID)
    case error(String)
}
