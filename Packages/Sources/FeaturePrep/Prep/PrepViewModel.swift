import CoreModel
import Foundation
import Presentation
import PrepDomain
import TripDomain

@MainActor
final class PrepViewModel: ObservableObject {
    @Published private(set) var state: PrepUiState
    let effects = EffectQueue<PrepUiEffect>()

    private let prep: any PrepRepository
    private let observeTripMembers: ObserveTripMembersUseCase
    /// The sheet opens on the kind used last (SCR-036 §1.1).
    private var lastKind: PrepKind = .task
    private var expandedKey: String { "prep.doneExpanded.\(state.tripId.rawValue)" }

    init(tripId: TripID, prep: any PrepRepository, observeTripMembers: ObserveTripMembersUseCase) {
        self.prep = prep
        self.observeTripMembers = observeTripMembers
        state = PrepUiState(tripId: tripId)
        state.isDoneExpanded = UserDefaults.standard.bool(forKey: expandedKey)
    }

    func observe() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.observeItems() }
            group.addTask { await self.observeMembers() }
            group.addTask { await self.observeConflicts() }
        }
    }

    private func observeItems() async {
        for await items in prep.observeItems(state.tripId) {
            state.items = items
            state.isLoading = false
        }
    }

    private func observeMembers() async {
        for await value in observeTripMembers(state.tripId) {
            state.trip = value.trip
            state.members = value.members
            if let trip = value.trip { state.today = trip.today() }
        }
    }

    /// A claim someone else won first (409): the row already shows them; say who.
    private func observeConflicts() async {
        for await conflict in prep.observeConflicts(state.tripId) {
            if let holder = conflict.assigneeId, holder != state.me, let name = state.member(holder)?.displayName {
                effects.send(.message(tr("prp_claimed_by_other", ["name": name]), isError: false))
            } else {
                effects.send(.message(tr("sync_taken_latest"), isError: false))
            }
        }
    }

    func send(_ intent: PrepIntent) {
        switch intent {
        case .add: openAdd()
        case .openSuggest: if state.canSuggest { state.suggest = PrepSuggest() }
        case .toggleDone(let id):
            guard let me = state.me, !state.isReadOnly, let item = item(id) else { return }
            run { try await self.prep.setDone(id, !item.isDone, by: me) }
        case .claim(let id):
            guard let me = state.me, !state.isReadOnly else { return }
            run { try await self.prep.setAssignee(id, me) }
        case .askUnclaim(let id): if !state.isReadOnly { state.unclaimTarget = id }
        case .confirmUnclaim:
            guard let id = state.unclaimTarget else { return }
            state.unclaimTarget = nil
            run { try await self.prep.setAssignee(id, nil) }
        case .cancelUnclaim: state.unclaimTarget = nil
        case .edit(let id): openEdit(id)
        case .setTitle(let text): state.editor?.draft.title = String(text.prefix(PrepRules.titleMax))
        case .setKind(let kind):
            state.editor?.draft.kind = kind
            if kind == .item { state.editor?.draft.dueDate = nil }
        case .setAssignee(let member): state.editor?.draft.assigneeId = member
        case .setDue(let date): state.editor?.draft.dueDate = date
        case .setNote(let text): state.editor?.draft.note = String(text.prefix(PrepRules.noteMax))
        case .openNote: state.editor?.isNoteOpen = true
        case .editorAdd: addFromEditor(close: false)
        case .editorDone: addFromEditor(close: true)
        case .editorSave: saveEdit()
        case .editorDelete:
            guard let id = state.editor?.itemId else { return }
            state.editor = nil
            run { try await self.prep.delete([id]) }
        case .closeEditor: state.editor = nil
        case .toggleDoneSection:
            state.isDoneExpanded.toggle()
            UserDefaults.standard.set(state.isDoneExpanded, forKey: expandedKey)
        case .clearDone: if state.isOwner, !state.isReadOnly, !state.done.isEmpty { state.isClearConfirmShown = true }
        case .confirmClear:
            state.isClearConfirmShown = false
            let ids = state.done.map(\.id)
            run { try await self.prep.delete(ids) }
        case .cancelClear: state.isClearConfirmShown = false
        case .toggleType(let type):
            guard var suggest = state.suggest else { return }
            if suggest.types.remove(type) == nil { suggest.types.insert(type) }
            state.suggest = suggest
        case .toggleSuggestion(let s):
            guard var suggest = state.suggest, !state.exists(s) else { return }
            if suggest.unchecked.remove(s.key) == nil { suggest.unchecked.insert(s.key) }
            state.suggest = suggest
        case .addSuggestions: addSuggestions()
        case .closeSuggest: state.suggest = nil
        }
    }

    private func item(_ id: PrepItemID) -> PrepItem? { state.items.first { $0.id == id } }

    private func openAdd() {
        guard !state.isReadOnly else { return }
        guard state.canAdd else { return effects.send(.message(tr("prp_limit"), isError: true)) }
        state.editor = PrepEditor(draft: PrepDraft(kind: lastKind))
    }

    private func openEdit(_ id: PrepItemID) {
        guard !state.isReadOnly, let item = item(id) else { return }
        let holder = PrepRules.assignee(item, active: state.active)
        state.editor = PrepEditor(
            itemId: id,
            draft: PrepDraft(kind: item.kind, title: item.title, note: item.note ?? "", assigneeId: holder, dueDate: item.dueDate),
            originalAssignee: holder, canDelete: state.canDelete(item), isNoteOpen: !(item.note ?? "").isEmpty
        )
    }

    /// "Thêm" keeps the sheet open with an empty name (kind / assignee / due stay); "Xong" saves what is typed and closes.
    private func addFromEditor(close: Bool) {
        guard let editor = state.editor, let me = state.me else { return }
        let title = editor.trimmedTitle
        if close { state.editor = nil }
        guard !title.isEmpty else { return }
        guard state.canAdd else { return effects.send(.message(tr("prp_limit"), isError: true)) }
        var draft = editor.draft
        draft.title = title
        lastKind = draft.kind
        if !close { state.editor?.draft.title = "" }
        run { try await self.prep.create(self.state.tripId, drafts: [draft], createdBy: me) }
    }

    private func saveEdit() {
        guard let editor = state.editor, let id = editor.itemId, !editor.trimmedTitle.isEmpty else { return }
        state.editor = nil
        let draft = editor.draft
        let assigneeChanged = draft.assigneeId != editor.originalAssignee
        run {
            try await self.prep.update(id, draft: draft)
            if assigneeChanged { try await self.prep.setAssignee(id, draft.assigneeId) }
        }
    }

    private func addSuggestions() {
        guard let me = state.me else { return }
        let picked = state.selectedSuggestions
        state.suggest = nil
        guard !picked.isEmpty else { return }
        let drafts = picked.map { PrepDraft(kind: $0.kind, title: tr($0.key)) }
        run {
            try await self.prep.create(self.state.tripId, drafts: drafts, createdBy: me)
            self.effects.send(.message(tr("prp_added_n", ["n": String(drafts.count)]), isError: false))
        }
    }

    /// Local writes only fail when the device DB does (CODING_RULES §8.1).
    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        Task {
            do { try await work() } catch { effects.send(.message(tr("err_local_write_failed"), isError: true)) }
        }
    }
}
