import CoreModel
import Foundation

/// Entities that can be written offline in 1.0.0 (Domain Requirements §9.2); raw value = `pending_mutations.entity`.
public enum SyncEntity: String, Sendable, Codable {
    case expense, place
    case placeVote = "place_vote"
    case tripFavorite = "trip_favorite"
    /// Create only (CHAT.md §7.2).
    case chatMessage = "chat_message"
    /// Chuẩn bị (SCR-036): create / fields / done / assignee / delete.
    case prepItem = "prep_item"
}

public enum SyncOperation: String, Sendable, Codable {
    case create, update, delete
}

/// One row of `pending_mutations` as seen by the UI (SCR-025).
public struct SyncItem: Identifiable, Sendable, Equatable {
    public enum Status: String, Sendable { case queued, sending, rejected }

    public let id: MutationID
    public let tripId: TripID
    public let entity: SyncEntity
    public let entityId: String
    /// Human label of the entity at write time (expense title, place name…).
    public let label: String
    public let operation: SyncOperation
    public var status: Status
    public let clientAt: Date
    public var rejectReason: RejectReason?
    /// The user is no longer a member of the trip (FR-SYNC-08): only discard is possible.
    public var isOrphan: Bool

    public init(
        id: MutationID, tripId: TripID, entity: SyncEntity, entityId: String, label: String,
        operation: SyncOperation, status: Status, clientAt: Date, rejectReason: RejectReason? = nil, isOrphan: Bool = false
    ) {
        self.id = id
        self.tripId = tripId
        self.entity = entity
        self.entityId = entityId
        self.label = label
        self.operation = operation
        self.status = status
        self.clientAt = clientAt
        self.rejectReason = rejectReason
        self.isOrphan = isOrphan
    }

    /// Rejected expenses/places reopen their form with the draft; favourites and votes can only be discarded.
    public var canEdit: Bool {
        status == .rejected && !isOrphan && (entity == .expense || entity == .place)
    }

    /// A rejected chat message is sent again as is, same id (SCR-025 FR-11, SYN-08); it has no "Sửa".
    public var canResend: Bool { status == .rejected && !isOrphan && entity == .chatMessage }
}

/// Outbox of one trip, oldest first (send order).
public struct TripSyncState: Sendable, Equatable, Identifiable {
    public let tripId: TripID
    public let items: [SyncItem]

    public init(tripId: TripID, items: [SyncItem]) {
        self.tripId = tripId
        self.items = items
    }

    public var id: TripID { tripId }
    /// The head of the queue is rejected → the trip stops sending (FR-SYNC-03).
    public var isPaused: Bool { items.first?.status == .rejected }
    public var blockingItem: SyncItem? { isPaused ? items.first : nil }
    public var rejected: [SyncItem] { items.filter { $0.status == .rejected } }
    public var pending: [SyncItem] { items.filter { $0.status != .rejected } }
}

public struct SyncState: Sendable, Equatable {
    public let trips: [TripSyncState]

    public init(trips: [TripSyncState]) { self.trips = trips }

    public static let empty = SyncState(trips: [])

    /// Badge "n mục chờ đồng bộ" (FR-SYNC-05): queued + sending + rejected.
    public var totalUnsynced: Int { trips.reduce(0) { $0 + $1.items.count } }
    public func trip(_ id: TripID) -> TripSyncState? { trips.first { $0.tripId == id } }
}

/// Badge state of one entity derived from its pending mutations (FR-SYNC-05).
public struct EntitySyncState: Sendable, Equatable {
    public let status: SyncStatus
    public let rejectReason: RejectReason?

    public init(status: SyncStatus, rejectReason: RejectReason?) {
        self.status = status
        self.rejectReason = rejectReason
    }
}
