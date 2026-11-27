import CoreModel
import DesignSystem
import Foundation
import TripDomain

struct MembersUiState: Equatable {
    var isLoading = true
    var loadError: AppError.Code?
    var trip: Trip?
    /// Active members, Owner first.
    var members: [TripMember] = []
    /// Pending join requests, newest first.
    var requests: [JoinRequest] = []
    var requestsFailed = false
    var isOnline = true
    /// Request / member ids with a write in flight.
    var busy: Set<String> = []
    var sheet: MembersSheet?
    var nameInput = ""
    var nameError: String?
    var dialog: MembersDialog?

    var isOwner: Bool { trip?.isOwner == true }
    var me: TripMember? { members.first(where: \.isMe) }
    /// Only Owner, alone, no pending request (SRS 2026-11-21).
    var isAlone: Bool { isOwner && members.count == 1 && requests.isEmpty }
    var canWrite: Bool { isOnline && trip?.isArchived == false }
    var showsRequests: Bool { isOwner && isOnline && !isAlone }
}

enum MembersSheet: Equatable, Identifiable {
    /// Shared "Mời bạn bè" sheet (SCR-028 §1.2).
    case invite
    /// Full-height "Chờ duyệt" list (2026-11-25).
    case pending
    case addPlaceholder
    case nickname(TripMember)
    /// Owner renames a placeholder (⋯ "Đổi tên").
    case rename(TripMember)
    case merge(TripMember)

    var id: String {
        switch self {
        case .invite: "invite"
        case .pending: "pending"
        case .addPlaceholder: "add"
        case .nickname(let member): "nick-\(member.id)"
        case .rename(let member): "rename-\(member.id)"
        case .merge(let member): "merge-\(member.id)"
        }
    }
}

enum MembersDialog: Equatable {
    case confirmRemove(TripMember)
    case confirmUnassign(TripMember)
    case confirmMerge(placeholder: TripMember, into: TripMember)
    /// E4 MEMBER_HAS_BALANCE. `owed` = the member is owed money.
    case hasBalance(TripMember, amount: String, owed: Bool)
    case unassignSettled(TripMember)
    case approveNameTaken(String)
}

enum MembersIntent: Sendable {
    case retryLoad
    case retryRequests
    case showQr
    case openInvite
    case openPending
    case linkCopied
    case approve(JoinRequestID)
    case reject(JoinRequestID)
    case openAddPlaceholder
    case openNickname(TripMember)
    case openRename(TripMember)
    case openMerge(TripMember)
    case nameChanged(String)
    case submitName
    case dismissSheet
    case remove(TripMember)
    case unassign(TripMember)
    case mergeInto(TripMember)
    case confirmDialog
    case dismissDialog
    case viewBalance(MemberID)
}

enum MembersUiEffect: Sendable {
    case snackbar(String, isError: Bool, retry: MembersIntent?)
    case showQr(InviteQrPayload)
    case openBalance(TripID, MemberID)
}
