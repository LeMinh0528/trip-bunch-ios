import ChatDomain
import CoreModel
import Foundation
import TripDomain

struct ChatUiState: Equatable {
    var tripId: TripID
    var trip: Trip?
    var members: [TripMember] = []
    var messages: [ChatMessage] = []
    /// First page request in flight (skeleton only while nothing is cached).
    var isFetching = true
    /// First page failed (E7 only while nothing is cached).
    var loadError: AppError.Code?
    /// Cursor of the next older page; nil = the top was reached (or not known yet).
    var olderCursor: String?
    var isLoadingOlder = false
    var loadOlderFailed = false
    var isOnline = true
    var draft = ""

    /// In the room: active members with an account (placeholders nobody claimed are not, SCR-019 §1.1).
    var roomMembers: [TripMember] {
        let active = members.filter { $0.isActive && !$0.isPlaceholder }
        return active.filter { $0.role == .owner } + active.filter { $0.role != .owner }
    }

    var memberCount: Int { members.isEmpty ? trip?.memberCount ?? 0 : roomMembers.count }
    var showsSkeleton: Bool { messages.isEmpty && isFetching }
    var showsError: Bool { messages.isEmpty && !isFetching && loadError != nil }
    var canSend: Bool { ChatRules.isSendable(draft) }
    var canLoadOlder: Bool { olderCursor != nil && !isLoadingOlder && !loadOlderFailed }

    func isMine(_ message: ChatMessage) -> Bool { message.senderMemberId == trip?.myMemberId }
    func sender(_ message: ChatMessage) -> TripMember? { members.first { $0.id == message.senderMemberId } }
}

enum ChatIntent {
    case draftChanged(String)
    case send
    case close
    case openMembers
    case loadOlder
    case retry
    case openRejected
}

enum ChatUiEffect: Sendable {
    case close
    case openMembers
    case openSyncStatus
    case closedRemotely
    case error(String)
}
