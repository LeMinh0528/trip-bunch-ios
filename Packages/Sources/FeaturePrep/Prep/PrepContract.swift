import CoreModel
import DesignSystem
import Foundation
import PrepDomain
import TripDomain

/// The add / edit sheet (SCR-036 §1.1). `itemId` nil = add.
struct PrepEditor: Equatable, Identifiable {
    var itemId: PrepItemID?
    var draft: PrepDraft
    /// Edit mode: assignee when the sheet opened (only a change is sent).
    var originalAssignee: MemberID?
    var canDelete = false
    var isNoteOpen = false

    var id: String { itemId?.rawValue ?? "new" }
    var isNew: Bool { itemId == nil }
    var trimmedTitle: String { draft.title.trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// Gợi ý sheet: chosen trip types + the suggestions the Owner unticked.
struct PrepSuggest: Equatable {
    var types: Set<PrepTripType> = []
    var unchecked: Set<String> = []
}

struct PrepUiState: Equatable {
    let tripId: TripID
    var isLoading = true
    var trip: Trip?
    var members: [TripMember] = []
    var items: [PrepItem] = []
    var isDoneExpanded = false
    var editor: PrepEditor?
    var suggest: PrepSuggest?
    var isClearConfirmShown = false
    var unclaimTarget: PrepItemID?
    var today = LocalDate(Date(), in: .current)

    var me: MemberID? { trip?.myMemberId }
    var isOwner: Bool { trip?.isOwner ?? false }
    /// Archived ⇒ read only; every other state stays editable (SRS-SCR-036-FR-06).
    var isReadOnly: Bool { trip?.isArchived ?? true }
    var active: Set<MemberID> { Set(members.filter(\.isActive).map(\.id)) }

    var open: [PrepItem] { PrepRules.sorted(items.filter { !$0.isDone }) }
    var tasks: [PrepItem] { open.filter { $0.kind == .task } }
    var shared: [PrepItem] { open.filter { $0.kind == .item } }
    /// Newest done first.
    var done: [PrepItem] { items.filter(\.isDone).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) } }
    var hint: PrepHint? { PrepRules.hint(items, me: me, active: active, today: today) }
    var canAdd: Bool { !isReadOnly && items.count < PrepRules.maxItems }
    var showsFab: Bool { !isReadOnly && !items.isEmpty }
    var canSuggest: Bool { isOwner && !isReadOnly }

    func member(_ id: MemberID?) -> TripMember? { id.flatMap { id in members.first { $0.id == id } } }
    /// The holder shown on the row: nil when nobody, or the assignee left the trip.
    func assignee(_ item: PrepItem) -> TripMember? { member(PrepRules.assignee(item, active: active)) }
    func canDelete(_ item: PrepItem) -> Bool { isOwner || item.createdBy == me }
    func isOverdue(_ item: PrepItem) -> Bool { !item.isDone && item.kind == .task && (item.dueDate.map { $0 < today } ?? false) }

    /// Assignee chips besides "Chưa ai" / "Tôi": the Owner sees every other active member (placeholders too).
    var otherMembers: [TripMember] { isOwner ? members.filter { $0.isActive && $0.id != me } : [] }

    /// First date offered by "Thêm hạn": the day before the trip starts, else today.
    var suggestedDue: LocalDate {
        guard let start = trip?.startDate, start.adding(days: -1) > today else { return today }
        return start.adding(days: -1)
    }

    // MARK: Gợi ý

    private var existingKeys: Set<String> { Set(items.map { PrepRules.key($0.title) }) }
    var suggestions: [PrepSuggestion] { PrepSuggestions.list(suggest?.types ?? []) }
    func exists(_ s: PrepSuggestion) -> Bool { existingKeys.contains(PrepRules.key(tr(s.key))) }
    func isChecked(_ s: PrepSuggestion) -> Bool { !exists(s) && !(suggest?.unchecked.contains(s.key) ?? false) }
    /// Ticked and new, capped at what the 300-item limit leaves.
    var selectedSuggestions: [PrepSuggestion] {
        Array(suggestions.filter(isChecked).prefix(max(0, PrepRules.maxItems - items.count)))
    }
}

enum PrepIntent {
    case add
    case openSuggest
    case toggleDone(PrepItemID)
    case claim(PrepItemID)
    case askUnclaim(PrepItemID)
    case confirmUnclaim
    case cancelUnclaim
    case edit(PrepItemID)
    // Sheet
    case setTitle(String)
    case setKind(PrepKind)
    case setAssignee(MemberID?)
    case setDue(LocalDate?)
    case setNote(String)
    case openNote
    case editorAdd
    case editorDone
    case editorSave
    case editorDelete
    case closeEditor
    // Đã xong
    case toggleDoneSection
    case clearDone
    case confirmClear
    case cancelClear
    // Gợi ý
    case toggleType(PrepTripType)
    case toggleSuggestion(PrepSuggestion)
    case addSuggestions
    case closeSuggest
}

enum PrepUiEffect: Sendable {
    case message(String, isError: Bool)
}
