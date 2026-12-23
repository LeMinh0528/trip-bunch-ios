import CoreModel
import Foundation

/// Trip as seen by the current user (`me` columns: role, favourite).
public struct Trip: Identifiable, Sendable, Equatable {
    public let id: TripID
    public var title: String
    /// "Lời nhắn" (1–2000).
    public var description: String
    public var icon: TripIconKey
    public var color: TripColorKey
    public var startDate: LocalDate?
    public var endDate: LocalDate?
    public var destinationName: String?
    /// IANA id; fixed after creation (FR-TRIP-11).
    public var timezone: String
    public var baseCurrency: CurrencyCode
    public var status: TripStatus
    public var archivedAt: Date?
    public var myMemberId: MemberID
    public var myRole: MemberRole
    public var isFavorite: Bool
    public var favoritedAt: Date?
    /// Cached join link (`trips.join_url`); nil until fetched online.
    public var joinURL: URL?
    /// ≥ 1 expense → base currency locked (FR-TRIP-03).
    public var hasExpenses: Bool
    public var version: Int
    /// Active members (`Trip.member_count`).
    public var memberCount: Int
    /// Up to 3 active members for the card avatars, owner first then `joined_at` (`Trip.member_preview`, SCR-003 FR-16).
    public var memberPreview: [MemberPreview]
    /// Owner switch of the group chat (FR-CHAT-13), off by default.
    public var chatEnabled: Bool

    public init(
        id: TripID, title: String, description: String, icon: TripIconKey, color: TripColorKey,
        startDate: LocalDate?, endDate: LocalDate?, destinationName: String?, timezone: String,
        baseCurrency: CurrencyCode, status: TripStatus, archivedAt: Date?, myMemberId: MemberID, myRole: MemberRole,
        isFavorite: Bool, favoritedAt: Date?, joinURL: URL?, hasExpenses: Bool, version: Int,
        memberCount: Int = 1, memberPreview: [MemberPreview] = [], chatEnabled: Bool = false
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.icon = icon
        self.color = color
        self.startDate = startDate
        self.endDate = endDate
        self.destinationName = destinationName
        self.timezone = timezone
        self.baseCurrency = baseCurrency
        self.status = status
        self.archivedAt = archivedAt
        self.myMemberId = myMemberId
        self.myRole = myRole
        self.isFavorite = isFavorite
        self.favoritedAt = favoritedAt
        self.joinURL = joinURL
        self.hasExpenses = hasExpenses
        self.version = version
        self.memberCount = memberCount
        self.memberPreview = memberPreview
        self.chatEnabled = chatEnabled
    }

    public var timeZone: TimeZone { TimeZone(identifier: timezone) ?? .current }
    public var isArchived: Bool { archivedAt != nil }
    public var isOwner: Bool { myRole == .owner }
    /// The chat button of SCR-028 shows, and the room stays open, only while this holds (CHAT.md R2).
    public var isChatOpen: Bool { chatEnabled && !isArchived }
    public var lockState: LockState { LockState(status: status, isArchived: isArchived) }

    /// "Today" in the trip timezone.
    public func today(now: Date = Date()) -> LocalDate { LocalDate(now, in: timeZone) }

    /// Home grouping (FR-TRIP-04).
    public func phase(now: Date = Date()) -> TripPhase {
        let today = today(now: now)
        switch status {
        case .settling, .settled: return .past
        case .ongoing: return .ongoing
        case .planning:
            guard let start = startDate else { return .upcoming }
            if start > today { return .upcoming }
            if let end = endDate, end < today { return .past }
            return .ongoing
        }
    }

    /// Owner prompt "Chuyến đi đã qua ngày kết thúc" (SCR-028/010).
    public func isPastEndDate(now: Date = Date()) -> Bool {
        guard let endDate, status == .ongoing || status == .planning, !isArchived else { return false }
        return today(now: now) > endDate
    }
}

/// `Trip.member_preview[]` item.
public struct MemberPreview: Sendable, Equatable, Identifiable {
    public let id: MemberID
    public let displayName: String
    public let isPlaceholder: Bool

    public init(id: MemberID, displayName: String, isPlaceholder: Bool) {
        self.id = id
        self.displayName = displayName
        self.isPlaceholder = isPlaceholder
    }
}

public enum TripPhase: String, Sendable, CaseIterable {
    case ongoing, upcoming, past
}

/// Domain Requirements §2.2: archived ⇒ everything locked; settling ⇒ expenses locked, itinerary notes only.
public struct LockState: Sendable, Equatable {
    public let status: TripStatus
    public let isArchived: Bool

    public init(status: TripStatus, isArchived: Bool) {
        self.status = status
        self.isArchived = isArchived
    }

    public var expensesLocked: Bool { isArchived || status == .settling || status == .settled }
    public var itineraryLocked: Bool { isArchived || status == .settled }
    /// Settling: only notes of places can change.
    public var itineraryNotesOnly: Bool { !isArchived && status == .settling }
    public var isReadOnly: Bool { isArchived || status == .settled }
}

public struct TripMember: Identifiable, Sendable, Equatable {
    public let id: MemberID
    public let tripId: TripID
    /// nil ⇒ placeholder (no account).
    public var userId: UserID?
    /// Name chosen by the server (nickname → account name → placeholder name, BR-USER-01).
    public var displayName: String
    public var role: MemberRole
    public var claimedAt: Date?
    public var leftAt: Date?
    public var isMe: Bool

    public init(
        id: MemberID, tripId: TripID, userId: UserID?, displayName: String, role: MemberRole,
        claimedAt: Date? = nil, leftAt: Date? = nil, isMe: Bool = false
    ) {
        self.id = id
        self.tripId = tripId
        self.userId = userId
        self.displayName = displayName
        self.role = role
        self.claimedAt = claimedAt
        self.leftAt = leftAt
        self.isMe = isMe
    }

    public var isPlaceholder: Bool { userId == nil }
    public var isClaimed: Bool { userId != nil && claimedAt != nil }
    public var isActive: Bool { leftAt == nil }
}

public struct JoinRequest: Identifiable, Sendable, Equatable {
    public enum Status: String, Sendable { case pending, approved, rejected, cancelled }

    public let id: JoinRequestID
    public let tripId: TripID
    public let requesterName: String
    /// Placeholder the requester claims, or nil when asking with a new name.
    public let claimMemberId: MemberID?
    public let claimName: String?
    public let newDisplayName: String?
    public let createdAt: Date
    public var status: Status
    /// Rejected because another request got the placeholder (`reject_reason = placeholder_taken`).
    public var isRejectedAsTaken: Bool

    public init(
        id: JoinRequestID, tripId: TripID, requesterName: String, claimMemberId: MemberID?, claimName: String?,
        newDisplayName: String?, createdAt: Date, status: Status, isRejectedAsTaken: Bool = false
    ) {
        self.isRejectedAsTaken = isRejectedAsTaken
        self.id = id
        self.tripId = tripId
        self.requesterName = requesterName
        self.claimMemberId = claimMemberId
        self.claimName = claimName
        self.newDisplayName = newDisplayName
        self.createdAt = createdAt
        self.status = status
    }
}

/// `GET /join/{token}` preview (SCR-016).
public struct JoinPreview: Sendable, Equatable {
    public let token: String
    public let tripId: TripID
    public let tripTitle: String
    public let icon: TripIconKey
    public let color: TripColorKey
    public let startDate: LocalDate?
    public let endDate: LocalDate?
    public let ownerName: String
    /// Names in the group (for the client-side duplicate check of a new name).
    public let memberNames: [String]
    public let unclaimedPlaceholders: [TripMember]
    public let myRequest: JoinRequest?
    public let alreadyMember: Bool

    public init(
        token: String, tripId: TripID, tripTitle: String, icon: TripIconKey, color: TripColorKey, startDate: LocalDate?,
        endDate: LocalDate?, ownerName: String, memberNames: [String], unclaimedPlaceholders: [TripMember],
        myRequest: JoinRequest?, alreadyMember: Bool
    ) {
        self.token = token
        self.tripId = tripId
        self.tripTitle = tripTitle
        self.icon = icon
        self.color = color
        self.startDate = startDate
        self.endDate = endDate
        self.ownerName = ownerName
        self.memberNames = memberNames
        self.unclaimedPlaceholders = unclaimedPlaceholders
        self.myRequest = myRequest
        self.alreadyMember = alreadyMember
    }
}

/// Trip fx rate: 1 `currency` = `rateToBase` base units (major units, decimal).
public struct FxRate: Sendable, Equatable, Identifiable {
    public let currency: CurrencyCode
    public var rateToBase: DecimalNumber
    /// Reference rate (`GET /fx/reference`), shown as "tham khảo".
    public var reference: DecimalNumber?

    public init(currency: CurrencyCode, rateToBase: DecimalNumber, reference: DecimalNumber? = nil) {
        self.currency = currency
        self.rateToBase = rateToBase
        self.reference = reference
    }

    public var id: CurrencyCode { currency }
}

/// Create / edit form payload (SCR-004).
public struct TripDraft: Sendable, Equatable {
    public var title: String
    public var description: String
    public var icon: TripIconKey
    public var color: TripColorKey
    public var startDate: LocalDate?
    public var endDate: LocalDate?
    public var destinationName: String
    public var timezone: String
    public var baseCurrency: CurrencyCode
    /// Create only: placeholder names for the group.
    public var placeholderNames: [String]

    public init(
        title: String = "", description: String = "", icon: TripIconKey = .plane, color: TripColorKey,
        startDate: LocalDate? = nil, endDate: LocalDate? = nil, destinationName: String = "",
        timezone: String, baseCurrency: CurrencyCode, placeholderNames: [String] = []
    ) {
        self.title = title
        self.description = description
        self.icon = icon
        self.color = color
        self.startDate = startDate
        self.endDate = endDate
        self.destinationName = destinationName
        self.timezone = timezone
        self.baseCurrency = baseCurrency
        self.placeholderNames = placeholderNames
    }

    public init(editing trip: Trip) {
        self.init(
            title: trip.title, description: trip.description, icon: trip.icon, color: trip.color,
            startDate: trip.startDate, endDate: trip.endDate, destinationName: trip.destinationName ?? "",
            timezone: trip.timezone, baseCurrency: trip.baseCurrency
        )
    }
}

public enum TripTransition: String, Sendable {
    case start, end, reopen
}
