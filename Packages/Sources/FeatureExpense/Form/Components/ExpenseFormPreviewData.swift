import CoreModel
import ExpenseDomain

enum ExpenseFormPreviewData {
    typealias F = PreviewFixtures

    private static func base() -> ExpenseFormUiState {
        var state = ExpenseFormUiState(phase: .content, trip: F.trip())
        state.members = F.members
        state.payer = F.minh
        state.receiver = F.lan
        state.participants = Set(F.members.map(\.id))
        state.onePerson = F.minh
        state.title = "Ăn tối hải sản"
        return state
    }

    private static func computed(_ state: ExpenseFormUiState) -> ExpenseFormUiState {
        var copy = state
        copy.preview = ExpenseFormMapping.preview(for: state)
        return copy
    }

    static var newVnd: ExpenseFormUiState {
        var state = base()
        state.amountText = "800000"
        return computed(state)
    }

    static var payerSheet: ExpenseFormUiState {
        var state = newVnd
        state.sheet = .payer
        return state
    }

    static var usd: ExpenseFormUiState {
        var state = base()
        state.currency = .usd
        state.amountText = "25.00"
        state.fxRateText = "25400"
        state.fxSource = .trip
        return computed(state)
    }

    static var customIncomplete: ExpenseFormUiState {
        var state = base()
        state.amountText = "1200000"
        state.splitMode = .custom
        state.customInputs = [F.minh: "500000", F.lan: "400000", F.phuc: "100000"]
        return computed(state)
    }

    static var transfer: ExpenseFormUiState {
        var state = base()
        state.kind = .transfer
        state.title = "Góp quỹ"
        state.amountText = "500000"
        return computed(state)
    }

    static var onePerson: ExpenseFormUiState {
        var state = base()
        state.amountText = "800000"
        state.splitMode = .one
        return computed(state)
    }

    static var percent: ExpenseFormUiState {
        var state = base()
        state.amountText = "1200000"
        state.splitMode = .custom
        state.customMode = .percent
        state.customInputs = [F.minh: "50", F.lan: "30", F.phuc: "20"]
        return computed(state)
    }

    static var shares: ExpenseFormUiState {
        var state = base()
        state.amountText = "1200000"
        state.splitMode = .custom
        state.customMode = .shares
        state.customInputs = [F.minh: "2", F.lan: "1", F.phuc: "1"]
        return computed(state)
    }

    static var discard: ExpenseFormUiState {
        var state = newVnd
        state.isDiscardConfirmVisible = true
        return state
    }
}
