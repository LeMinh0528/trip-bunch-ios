import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import Foundation
import Money
import TripDomain

@MainActor
final class ExpenseFormViewModel: ObservableObject {
    typealias State = ExpenseFormUiState

    @Published private(set) var state = State()
    let effects = EffectQueue<ExpenseFormUiEffect>()
    private let tripId: TripID
    private let expenseId: ExpenseID?
    private let prefill: ExpensePrefill?
    private let deps: ExpenseDependencies
    private var existing: Expense?
    private var tripRates: [FxRate] = []
    /// Rate, source and staleness when the rate field got focus, restored if it loses focus with no valid rate.
    private var fxBeforeEdit: (text: String, source: FxSource, isStale: Bool)?

    init(tripId: TripID, expenseId: ExpenseID?, prefill: ExpensePrefill?, dependencies: ExpenseDependencies) {
        self.tripId = tripId
        self.expenseId = expenseId
        self.prefill = prefill
        deps = dependencies
        state.isEdit = expenseId != nil
    }

    /// Loads once (the draft must not be overwritten while typing), then keeps fx rates fresh.
    func observe() async {
        if state.phase == .loading { await load() }
        for await rates in deps.trips.observeFxRates(tripId) {
            tripRates = rates
            if state.phase == .content, state.fxRateText.isEmpty { applyFxDefault() }
        }
    }

    private func load() async {
        var first: (Trip?, [TripMember])?
        for await value in combineLatest(deps.trips.observeTrip(tripId), deps.members.observeMembers(tripId)) {
            first = value
            break
        }
        guard let trip = first?.0, let members = first?.1 else {
            state.phase = .unavailable
            return
        }
        var expense: Expense?
        if let expenseId {
            for await value in deps.expenses.observeExpense(expenseId) {
                expense = value
                break
            }
            guard let found = expense, ExpensePermissions.canEdit(found, trip: trip, members: members) else {
                state.phase = .unavailable
                return
            }
        }
        setUp(trip: trip, members: members, expense: expense)
    }

    private func setUp(trip: Trip, members: [TripMember], expense: Expense?) {
        existing = expense
        var draft = State(phase: .content, isEdit: expense != nil, trip: trip)
        let involved = Set((expense?.payers ?? []).map(\.memberId) + (expense?.splits ?? []).map(\.memberId))
        draft.members = members.filter { $0.isActive || involved.contains($0.id) }
        let active = Set(members.filter(\.isActive).map(\.id))
        draft.currency = trip.baseCurrency
        draft.payer = trip.myMemberId
        draft.receiver = members.first { $0.isActive && $0.id != trip.myMemberId }?.id
        draft.participants = active
        draft.onePerson = trip.myMemberId
        if let prefill {
            draft.title = prefill.title
            draft.currency = prefill.amount.currency
            draft.amountText = MoneyFormat.editable(minor: prefill.amount.amount, currency: prefill.amount.currency)
            draft.category = prefill.category
        }
        if let expense { ExpenseFormMapping.fill(&draft, from: expense) }
        state = draft
        if expense == nil { applyFxDefault() }
        recompute()
    }

    func send(_ intent: ExpenseFormIntent) {
        if intent.editsForm { state.isDirty = true }
        switch intent {
        case .setKind(let kind): state.kind = kind
        case .setTitle(let title): state.title = String(title.prefix(100))
        case .setAmount(let text): state.amountText = text
        case .setCurrency(let currency):
            state.currency = currency
            state.sheet = nil
            state.fxRateText = ""
            applyFxDefault()
        case .setFxRate(let text):
            state.fxRateText = text
            state.fxSource = .manual
            state.fxIsStale = false
        case .fxRateFocusChanged(let isFocused):
            if isFocused {
                fxBeforeEdit = (state.fxRateText, state.fxSource, state.fxIsStale)
            } else {
                if let before = fxBeforeEdit, !Self.isValidRate(state.fxRateText), Self.isValidRate(before.text) {
                    (state.fxRateText, state.fxSource, state.fxIsStale) = before
                }
                fxBeforeEdit = nil
            }
        case .setCategory(let category):
            state.category = category
            state.sheet = nil
        case .setSpentAt(let date): state.spentAt = date
        case .setPayer(let member):
            state.payer = member
            state.sheet = nil
        case .setReceiver(let member):
            state.receiver = member
            state.sheet = nil
        case .setSplitMode(let mode): state.splitMode = mode
        case .setCustomMode(let mode):
            state.customMode = mode
            state.customInputs = [:]
        case .toggleParticipant(let member):
            if state.participants.contains(member) { state.participants.remove(member) } else { state.participants.insert(member) }
        case .setOnePerson(let member): state.onePerson = member
        case .setCustomInput(let member, let text): state.customInputs[member] = text
        case .setNote(let note): state.note = note
        case .showSheet(let sheet): state.sheet = sheet
        case .dismissSheet: state.sheet = nil
        case .save: save()
        case .close:
            if state.isDirty && state.phase == .content { state.isDiscardConfirmVisible = true } else { effects.send(.close) }
        case .confirmDiscard:
            state.isDiscardConfirmVisible = false
            effects.send(.close)
        case .cancelDiscard: state.isDiscardConfirmVisible = false
        }
        recompute()
    }

    /// Fx prefill order (FR-EXP-06): trip rate → reference rate → empty and required.
    private func applyFxDefault() {
        guard state.needsFx else {
            state.fxSource = .sameCurrency
            return
        }
        if let rate = tripRates.first(where: { $0.currency == state.currency }) {
            state.fxRateText = rate.rateToBase.description
            state.fxSource = .trip
            recompute()
            return
        }
        state.fxSource = .manual
        let currency = state.currency
        let base = state.base
        Task {
            guard let reference = try? await deps.referenceRate(currency, base: base),
                  state.currency == currency, state.fxRateText.isEmpty else { return }
            state.fxRateText = reference.rate.description
            state.fxSource = .reference(reference.asOf)
            state.fxIsStale = reference.asOf.days(until: LocalDate(Date(), in: state.trip?.timeZone ?? .current)) > 7
            recompute()
        }
    }

    private static func isValidRate(_ text: String) -> Bool {
        DecimalNumber(string: text)?.isPositive == true
    }

    private func recompute() {
        guard state.phase == .content else { return }
        state.preview = ExpenseFormMapping.preview(for: state)
    }

    private func save() {
        guard state.preview.canSave, !state.isSaving, let trip = state.trip,
              let draft = ExpenseFormMapping.draft(from: state) else { return }
        state.isSaving = true
        let existing = existing
        Task {
            do {
                try await deps.saveExpense(trip: trip, existing: existing, draft: draft)
                effects.send(.close)
            } catch let error as AppError where error.code == .tripLocked {
                effects.send(.snackbar(tr("err_trip_locked_body")))
            } catch {
                effects.send(.snackbar(tr("err_local_write_failed")))
            }
            state.isSaving = false
        }
    }
}
