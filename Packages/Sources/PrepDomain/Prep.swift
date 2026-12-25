import CoreModel
import Foundation

public enum PrepItemTag {}
public typealias PrepItemID = Identifier<PrepItemTag>

/// `task` = Việc cần làm (optional due date), `item` = Đồ mang chung (SCR-036).
public enum PrepKind: String, Sendable, CaseIterable {
    case task, item
}

/// One row of the trip's shared "Chuẩn bị" list.
public struct PrepItem: Identifiable, Sendable, Equatable {
    public let id: PrepItemID
    public let tripId: TripID
    public var kind: PrepKind
    public var title: String
    public var note: String?
    /// nil ⇒ nobody (an assignee who left the trip also counts as nobody, see `PrepRules.assignee`).
    public var assigneeId: MemberID?
    public var dueDate: LocalDate?
    public var doneAt: Date?
    public var doneBy: MemberID?
    public let createdBy: MemberID
    public let createdAt: Date
    public var syncStatus: SyncStatus

    public init(
        id: PrepItemID, tripId: TripID, kind: PrepKind, title: String, note: String?, assigneeId: MemberID?,
        dueDate: LocalDate?, doneAt: Date?, doneBy: MemberID?, createdBy: MemberID, createdAt: Date, syncStatus: SyncStatus
    ) {
        self.id = id
        self.tripId = tripId
        self.kind = kind
        self.title = title
        self.note = note
        self.assigneeId = assigneeId
        self.dueDate = dueDate
        self.doneAt = doneAt
        self.doneBy = doneBy
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.syncStatus = syncStatus
    }

    public var isDone: Bool { doneAt != nil }
}

/// What the add / edit sheet produces.
public struct PrepDraft: Sendable, Equatable {
    public var kind: PrepKind
    public var title: String
    public var note: String
    public var assigneeId: MemberID?
    /// Tasks only; dropped for items.
    public var dueDate: LocalDate?

    public init(kind: PrepKind = .task, title: String = "", note: String = "", assigneeId: MemberID? = nil, dueDate: LocalDate? = nil) {
        self.kind = kind
        self.title = title
        self.note = note
        self.assigneeId = assigneeId
        self.dueDate = dueDate
    }
}

/// The trip's prep list: offline-first (local row + outbox), like places.
public protocol PrepRepository: Sendable {
    /// Every live item of the trip, oldest first.
    func observeItems(_ tripId: TripID) -> AsyncStream<[PrepItem]>
    /// A queued write hit 409 (claim taken by someone else first): the item and who holds it now, already stored.
    func observeConflicts(_ tripId: TripID) -> AsyncStream<(id: PrepItemID, assigneeId: MemberID?)>
    func create(_ tripId: TripID, drafts: [PrepDraft], createdBy: MemberID) async throws
    /// Kind / title / note / due date; the assignee goes through `setAssignee`.
    func update(_ id: PrepItemID, draft: PrepDraft) async throws
    func setDone(_ id: PrepItemID, _ done: Bool, by member: MemberID) async throws
    func setAssignee(_ id: PrepItemID, _ member: MemberID?) async throws
    func delete(_ ids: [PrepItemID]) async throws
}

/// SCR-036 §1.2 hint under the progress bar: the first that applies.
public enum PrepHint: Sendable, Equatable {
    case overdue(title: String)
    case unclaimed(Int)
    case mine(Int)
    case dueSoon(title: String, date: LocalDate)
    case left(Int)
}

public enum PrepRules {
    /// Items per trip, done ones included (SRS-SCR-036-FR-07).
    public static let maxItems = 300
    public static let titleMax = 80
    public static let noteMax = 300

    /// The holder as the UI shows it: nobody when the assignee is no longer an active member.
    public static func assignee(_ item: PrepItem, active: Set<MemberID>) -> MemberID? {
        item.assigneeId.flatMap { active.contains($0) ? $0 : nil }
    }

    /// Open items: nearest due date first (no date last), then the order they were added.
    public static func sorted(_ items: [PrepItem]) -> [PrepItem] {
        items.sorted { a, b in
            switch (a.dueDate, b.dueDate) {
            case let (x?, y?) where x != y: x < y
            case (_?, nil): true
            case (nil, _?): false
            default: (a.createdAt, a.id) < (b.createdAt, b.id)
            }
        }
    }

    public static func hint(_ items: [PrepItem], me: MemberID?, active: Set<MemberID>, today: LocalDate) -> PrepHint? {
        let open = sorted(items.filter { !$0.isDone })
        guard !open.isEmpty else { return nil }
        if let late = open.first(where: { $0.kind == .task && ($0.dueDate.map { $0 < today } ?? false) }) {
            return .overdue(title: late.title)
        }
        let unclaimed = open.filter { assignee($0, active: active) == nil }.count
        if unclaimed > 0 { return .unclaimed(unclaimed) }
        let mine = open.filter { me != nil && assignee($0, active: active) == me }.count
        if mine > 0 { return .mine(mine) }
        if let soon = open.first(where: { $0.kind == .task && ($0.dueDate.map { $0 <= today.adding(days: 3) } ?? false) }),
           let date = soon.dueDate {
            return .dueSoon(title: soon.title, date: date)
        }
        return .left(open.count)
    }

    /// Duplicate check of Gợi ý: case and diacritics insensitive ("Đặt phòng" = "dat phong").
    public static func key(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "d")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}

/// Gợi ý (SCR-036 §1.3): built-in sets, `key` = the string key of the title (`prp_sg_*`).
public enum PrepTripType: String, Sendable, CaseIterable {
    case beach, cold, camping, abroad, city
}

public struct PrepSuggestion: Sendable, Hashable {
    public let key: String
    public let kind: PrepKind

    init(_ key: String, _ kind: PrepKind) {
        self.key = "prp_sg_\(key)"
        self.kind = kind
    }
}

public enum PrepSuggestions {
    /// Always included.
    public static let basic: [PrepSuggestion] = [
        .init("book_stay", .task), .init("book_transport", .task), .init("meetup", .task),
        .init("first_aid", .item), .init("power_bank", .item), .init("extension", .item),
    ]

    public static func of(_ type: PrepTripType) -> [PrepSuggestion] {
        switch type {
        case .beach: [.init("tide", .task), .init("sunscreen", .item), .init("float", .item), .init("wp_speaker", .item),
                      .init("phone_pouch", .item)]
        case .cold: [.init("weather", .task), .init("rent_bike", .task), .init("kettle", .item), .init("snacks", .item),
                     .init("flashlight", .item)]
        case .camping: [.init("book_camp", .task), .init("rent_tent", .task), .init("tent", .item), .init("stove", .item),
                        .init("lighter", .item), .init("trash_bags", .item), .init("lantern", .item)]
        case .abroad: [.init("passport", .task), .init("visa", .task), .init("insurance", .task), .init("cash", .task),
                       .init("sim", .task), .init("adapter", .item)]
        case .city: [.init("book_table", .task), .init("tickets", .task), .init("umbrella", .item)]
        }
    }

    /// Basic + the chosen types (in `allCases` order), without repeats.
    public static func list(_ types: Set<PrepTripType>) -> [PrepSuggestion] {
        var seen: Set<PrepSuggestion> = []
        return (basic + PrepTripType.allCases.filter(types.contains).flatMap(of)).filter { seen.insert($0).inserted }
    }
}
