import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import Foundation
import Money

/// Form state ↔ domain draft, and the live preview/counters. Money math stays in `Money` / ExpenseDomain.
enum ExpenseFormMapping {
    typealias State = ExpenseFormUiState

    static func fill(_ state: inout State, from expense: Expense) {
        state.kind = expense.kind
        state.title = expense.title
        state.currency = expense.amount.currency
        state.amountText = MoneyFormat.editable(minor: expense.amount.amount, currency: expense.amount.currency)
        state.fxRateText = expense.amount.currency == state.base ? "" : expense.fxRate.description
        state.fxSource = expense.fxSource
        state.category = expense.category ?? .food
        state.spentAt = expense.spentAt
        state.payer = expense.payers.first?.memberId
        state.note = expense.note ?? ""
        let splitMembers = expense.splits.map(\.memberId)
        if expense.isTransfer {
            state.receiver = splitMembers.first
            return
        }
        switch expense.splitMethod {
        case .equal where splitMembers.count == 1:
            state.splitMode = .one
            state.onePerson = splitMembers.first
        case .equal:
            state.splitMode = .equal
            state.participants = Set(splitMembers)
        case .exact:
            state.splitMode = .custom
            state.customMode = .exact
            state.customInputs = Dictionary(uniqueKeysWithValues: expense.splits.map {
                ($0.memberId, MoneyFormat.editable(minor: $0.amount, currency: expense.amount.currency))
            })
        case .percent, .shares:
            state.splitMode = .custom
            state.customMode = expense.splitMethod == .percent ? .percent : .shares
            state.customInputs = Dictionary(uniqueKeysWithValues: expense.splits.map {
                ($0.memberId, $0.inputValue?.description ?? "")
            })
        }
    }

    static func amountMinor(_ state: State) -> Int64? {
        Currency.minorUnits(from: state.amountText, currency: state.currency)
    }

    static func splitInput(_ state: State) -> SplitInput {
        let ids = state.members.filter(\.isActive).map(\.id)
        switch state.splitMode {
        case .equal: return .equal(ids.filter { state.participants.contains($0) })
        case .one: return .equal(state.onePerson.map { [$0] } ?? [])
        case .custom:
            switch state.customMode {
            case .exact:
                return .exact(Dictionary(uniqueKeysWithValues: ids.map {
                    ($0, Currency.minorUnits(from: state.customInputs[$0] ?? "", currency: state.currency) ?? 0)
                }))
            case .percent: return .percent(decimals(state, ids))
            case .shares: return .shares(decimals(state, ids))
            }
        }
    }

    private static func decimals(_ state: State, _ ids: [MemberID]) -> [MemberID: DecimalNumber] {
        Dictionary(uniqueKeysWithValues: ids.map { ($0, DecimalNumber(string: state.customInputs[$0] ?? "") ?? DecimalNumber(0)) })
    }

    static func draft(from state: State) -> ExpenseDraft? {
        guard let amount = amountMinor(state), let payer = state.payer else { return nil }
        let isTransfer = state.kind == .transfer
        return ExpenseDraft(
            kind: state.kind,
            title: state.title,
            amount: Money(amount, state.currency),
            fxRate: state.needsFx ? DecimalNumber(string: state.fxRateText) : nil,
            fxSource: state.fxSource,
            category: state.category,
            spentAt: state.spentAt,
            payers: [payer: amount],
            split: isTransfer ? .equal(state.receiver.map { [$0] } ?? []) : splitInput(state),
            note: state.note
        )
    }

    static func preview(for state: State) -> State.Preview {
        var preview = State.Preview()
        let amount = amountMinor(state)
        if !state.amountText.isEmpty, (amount ?? 0) <= 0 { preview.amountError = tr("exf_err_amount") }
        if state.kind == .expense, state.splitMode == .custom, let amount { preview.status = counter(state, amount: amount) }
        guard let draft = draft(from: state) else { return preview }
        do {
            let computed = try PreviewSplitUseCase.compute(draft, base: state.base)
            preview.amountBase = computed.amountBase
            preview.lines = Dictionary(uniqueKeysWithValues: computed.splits.map {
                ($0.memberId, State.Preview.Line(amount: $0.amount, amountBase: $0.amountBase))
            })
            let titleOK = !state.title.trimmingCharacters(in: .whitespaces).isEmpty
            // TODO(domain): "from ≠ to" for transfers belongs in ExpenseDomain validation.
            let transferOK = state.kind == .expense || (state.receiver != nil && state.receiver != state.payer)
            preview.canSave = titleOK && transferOK && !state.isSaving
        } catch ExpenseDraftError.fxRequired {
            preview.fxError = tr("exf_err_fx_required", ["currency": state.currency.rawValue, "base": state.base.rawValue])
        } catch ExpenseDraftError.split(let error) {
            preview.splitError = splitMessage(error)
        } catch {
            // amountNotPositive / titleRequired already shown at their fields.
        }
        return preview
    }

    private static func splitMessage(_ error: MoneyError) -> String? {
        switch error {
        case .noParticipants: tr("exf_err_no_split_member")
        case .sharesSumZero: tr("exf_err_split_shares")
        case .percentTooPrecise, .sharesNotHalfSteps, .negativeAmount: tr("exf_err_split_input")
        // Shown by the counter bar.
        case .exactSumMismatch, .percentSumNot100: nil
        default: tr("exf_err_split_input")
        }
    }

    /// "Còn lại 200.000đ" / "Thừa 5%" / "Đã chia đủ" / "Tổng 4 phần · 1 phần = 300.000đ".
    private static func counter(_ state: State, amount: Int64) -> State.Preview.Status {
        let ids = state.members.filter(\.isActive).map(\.id)
        switch state.customMode {
        case .exact:
            let sum = ids.reduce(Int64(0)) { $0 + (Currency.minorUnits(from: state.customInputs[$1] ?? "", currency: state.currency) ?? 0) }
            let left = Money(amount - sum, state.currency)
            if sum == amount { return .complete(tr("exf_split_done")) }
            // "Đã chia 1.000.000đ · Còn lại 200.000đ" (wireframe SCR-011).
            let rest = sum < amount
                ? tr("exf_split_remaining_amount", ["amount": MoneyFormat.string(left)])
                : tr("exf_split_over_amount", ["amount": MoneyFormat.string(left.negated)])
            return .incomplete(tr("common_dot_join", [
                "a": tr("exf_split_allocated", ["amount": MoneyFormat.string(Money(sum, state.currency))]), "b": rest,
            ]))
        case .percent:
            let sum = ids.reduce(Int64(0)) { $0 + (DecimalNumber(string: state.customInputs[$1] ?? "")?.mantissa(atScale: 2) ?? 0) }
            if sum == 10_000 {
                return .complete(tr("common_dot_join", [
                    "a": tr("exf_split_done_percent"), "b": MoneyFormat.string(Money(amount, state.currency)),
                ]))
            }
            let left = DecimalNumber(mantissa: abs(10_000 - sum), scale: 2).description
            return .incomplete(tr(sum < 10_000 ? "exf_split_remaining_percent" : "exf_split_over_percent", ["percent": left]))
        case .shares:
            let tenths = ids.reduce(Int64(0)) { $0 + (DecimalNumber(string: state.customInputs[$1] ?? "")?.mantissa(atScale: 1) ?? 0) }
            guard tenths > 0 else { return .incomplete(tr("exf_err_split_shares")) }
            let total = DecimalNumber(mantissa: tenths, scale: 1).description
            // One share in display only: amount × 10 / tenths, integer division.
            let one = Money(amount * 10 / tenths, state.currency)
            return .complete(tr("common_dot_join", [
                "a": tr("exf_split_total_shares", ["n": total]),
                "b": tr("exf_split_one_share", ["amount": MoneyFormat.string(one)]),
            ]))
        }
    }
}
