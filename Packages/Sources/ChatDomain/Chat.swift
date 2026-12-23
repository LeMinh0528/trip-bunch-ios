import CoreModel
import Foundation

public enum ChatMessageTag {}
public typealias ChatMessageID = Identifier<ChatMessageTag>

/// One text message of a trip's group chat (CHAT.md §4; system messages are after 1.0.0).
public struct ChatMessage: Identifiable, Sendable, Equatable {
    public let id: ChatMessageID
    public let tripId: TripID
    /// Member of the trip, not the user: the name shown is the member's current one.
    public let senderMemberId: MemberID
    public let body: String
    /// Server time once sent; device time while waiting (pending messages sort last anyway, R9).
    public let createdAt: Date
    /// pending = still in the outbox ("đang gửi"), rejected = waiting at SCR-025.
    public let syncStatus: SyncStatus

    public init(id: ChatMessageID, tripId: TripID, senderMemberId: MemberID, body: String, createdAt: Date, syncStatus: SyncStatus) {
        self.id = id
        self.tripId = tripId
        self.senderMemberId = senderMemberId
        self.body = body
        self.createdAt = createdAt
        self.syncStatus = syncStatus
    }
}

/// Messages live in the local DB (filled by delta pull and the pages below); sending goes through the outbox.
public protocol ChatRepository: Sendable {
    /// Every local message of the trip, oldest first, the ones not yet sent last in send order (R9).
    func observeMessages(_ tripId: TripID) -> AsyncStream<[ChatMessage]>
    /// One page of 50 from the server, newest first when `cursor` is nil, stored locally. Returns the cursor of the
    /// next older page, nil when there is none.
    func loadPage(_ tripId: TripID, cursor: String?) async throws -> String?
    /// Local row + outbox row in one transaction (CHT-04); `SyncEngine` sends it in the trip's order.
    func send(_ tripId: TripID, body: String) async throws
    /// Red dot of the chat button: a message from someone else newer than the last read. A trip seen for the first
    /// time starts with what is already there counted as read (no dot for old history).
    func observeHasUnread(_ tripId: TripID) -> AsyncStream<Bool>
    /// The room is on screen: everything in it counts as read (stored on the device).
    func markRead(_ tripId: TripID) async
}

/// R5: text, 1–2,000 Unicode code points after trimming.
public enum ChatRules {
    public static let maxLength = 2000

    public static func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    public static func isSendable(_ text: String) -> Bool {
        let body = trimmed(text)
        return !body.isEmpty && body.unicodeScalars.count <= maxLength
    }

    /// The composer never holds more than the limit (SCR-019 AC-11).
    public static func capped(_ text: String) -> String {
        guard text.unicodeScalars.count > maxLength else { return text }
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: text.unicodeScalars.prefix(maxLength))
        return String(scalars)
    }
}

public struct SendChatMessageUseCase: Sendable {
    private let chat: any ChatRepository
    public init(chat: any ChatRepository) { self.chat = chat }

    /// Sends the trimmed text (inner line breaks kept); throws `.validation` when it breaks R5.
    public func callAsFunction(_ tripId: TripID, text: String) async throws {
        guard ChatRules.isSendable(text) else { throw AppError(.validation) }
        try await chat.send(tripId, body: ChatRules.trimmed(text))
    }
}
