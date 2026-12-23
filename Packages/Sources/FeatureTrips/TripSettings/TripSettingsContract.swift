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
    /// nil: one-line bar.
    let title: String?
    let message: String
    /// "Xem số dư của bạn" (leave refused because of a balance); the bar then stays until closed.
    var showsBalanceAction = false
    /// "Bỏ lưu trữ" (reopen refused because the trip is archived, TRIP_LOCKED).
    var showsUnarchiveAction = false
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
    /// Some member balance ≠ 0: the archive dialog warns about it.
    var hasOpenBalance = false
    var sheet: TripSettingsSheet?
    var confirm: TripSettingsConfirm?
    var fxError: String?
    var deleteText = ""
    /// Value asked of `PUT /trips/{id}/chat` while it runs; nil = show the trip's value (a failure reverts, TSE-14).
    var chatSwitch: Bool?

    var isOwner: Bool { trip?.isOwner ?? false }
    var canAct: Bool { isOnline && !isSubmitting }
    /// Owner of a trip that is not read-only (archived / settled): edit the trip, add or change fx rates.
    /// "Thường dùng" of the fx-rate currency picker.
    var frequentCurrencies: [CurrencyCode] { CoreModel.frequentCurrencies(default: nil, tripCurrencies: []) }
    var canEditTrip: Bool { isOwner && trip?.lockState.isReadOnly == false }
    var transitions: [TripTransition] { trip.map(ChangeTripStatusUseCase.available(for:)) ?? [] }
    var transferCandidates: [TripMember] { members.filter { !$0.isPlaceholder && $0.isActive && !$0.isMe } }
    /// "Trò chuyện nhóm" group: Owner only, hidden once archived (CHAT.md R1).
    var showsChatSection: Bool { isOwner && trip?.isArchived == false }
    var chatEnabled: Bool { chatSwitch ?? trip?.chatEnabled ?? false }
    var canToggleChat: Bool { isOnline && chatSwitch == nil }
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
    case chatToggled(Bool)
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
