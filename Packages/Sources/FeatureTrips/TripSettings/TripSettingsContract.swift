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

/// E4: why the action is refused, shown as a rule snackbar with ✕.
struct TripSettingsExplain: Equatable {
    let title: String
    let message: String
    /// "Xem số dư của bạn" (leave refused because of a balance); the bar then stays until closed.
    var showsBalanceAction = false
    /// INVALID_TRANSITION: the trip changed elsewhere (sync glyph).
    var tripChanged = false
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
    var fxError: String?
    var deleteText = ""

    var isOwner: Bool { trip?.isOwner ?? false }
    var canAct: Bool { isOnline && !isSubmitting }
    /// Owner of a trip that is not read-only (archived / settled): edit the trip, add or change fx rates.
    /// "Thường dùng" of the fx-rate currency picker.
    var frequentCurrencies: [CurrencyCode] { CoreModel.frequentCurrencies(default: nil, tripCurrencies: []) }
    var canEditTrip: Bool { isOwner && trip?.lockState.isReadOnly == false }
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
    case viewMyBalance
    case back
}

enum TripSettingsUiEffect: Sendable {
    case editTrip
    case back
    case removed
    case myBalance(MemberID)
    case error(String)
    case explain(TripSettingsExplain)
}
