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
    var canAddPlaceholder: Bool { isOwner && !isAlone }
    /// Owner manages everyone but themself.
    func canManage(_ member: TripMember) -> Bool { isOwner && !member.isMe }
    /// A claimed placeholder can be unassigned until the trip is settled.
    func canUnassign(_ member: TripMember) -> Bool { member.isClaimed && trip?.status != .settled }
    /// "Gộp vào thành viên…": real members only.
    var mergeCandidates: [TripMember] { members.filter { !$0.isPlaceholder } }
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
    /// E4: a trip rule refused the action — rule snackbar with ✕. `balanceOf`: MEMBER_HAS_BALANCE, the way out is
    /// "Xem số dư của {name}" (then it stays until closed).
    case rule(title: String, message: String, balanceOf: TripMember?)
    case showQr(InviteQrPayload)
    case openBalance(TripID, MemberID)
}
