import CoreModel
import ExpenseDomain
import Foundation
import TripDomain

struct ExpenseFormUiState: Equatable {
    enum Phase: Equatable { case loading, content, unavailable }
    enum SplitMode: Int, CaseIterable { case equal, one, custom }
    enum CustomMode: Int, CaseIterable { case exact, percent, shares }
    enum Sheet: Equatable { case currency, category, payer, receiver }

    /// Live result of PreviewSplitUseCase + counters, recomputed by the ViewModel after every change.
    struct Preview: Equatable {
        struct Line: Equatable {
            let amount: Int64
            let amountBase: Int64
        }

        enum Status: Equatable {
            case none
            /// Amber bar: "Còn lại …" / "Thừa …" / "Còn 20%".
            case incomplete(String)
            /// Green bar: "Đã chia đủ" / "Đã đủ 100%" / "Tổng 4 phần".
            case complete(String)
        }

        var lines: [MemberID: Line] = [:]
        var amountBase: Int64?
        var status: Status = .none
        var amountError: String?
        var fxError: String?
        var splitError: String?
        var canSave = false
    }

    var phase: Phase = .loading
    var isEdit = false
    var trip: Trip?
    /// Members that can be chosen (active, plus those already on the edited expense).
    var members: [TripMember] = []
    var kind: ExpenseKind = .expense
    var title = ""
    var amountText = ""
    var currency: CurrencyCode = .vnd
    var fxRateText = ""
    var fxSource: FxSource = .sameCurrency
    var fxIsStale = false
    var category: ExpenseCategory = .food
    var spentAt = Date()
    var payer: MemberID?
    var receiver: MemberID?
    var splitMode: SplitMode = .equal
    var customMode: CustomMode = .exact
    var participants: Set<MemberID> = []
    var onePerson: MemberID?
    var customInputs: [MemberID: String] = [:]
    var note = ""
    var sheet: Sheet?
    var isSaving = false
    var preview = Preview()
    /// Something was typed or changed since the form opened (closing then asks EXF-13).
    var isDirty = false
    var isDiscardConfirmVisible = false

    var base: CurrencyCode { trip?.baseCurrency ?? .vnd }
    var needsFx: Bool { currency != base }
    /// "Thường dùng" of the currency picker.
    var frequentCurrencies: [CurrencyCode] { CoreModel.frequentCurrencies(default: nil, tripCurrencies: []) }
    /// Payer / receiver pickers: active members only.
    var activeMembers: [TripMember] { members.filter(\.isActive) }
}

enum ExpenseFormIntent {
    case setKind(ExpenseKind)
    case setTitle(String)
    case setAmount(String)
    case setCurrency(CurrencyCode)
    case setFxRate(String)
    /// The rate field gained / lost focus: losing it with no valid rate puts back the rate it had (FR-EXP-06).
    case fxRateFocusChanged(Bool)
    case setCategory(ExpenseCategory)
    case setSpentAt(Date)
    case setPayer(MemberID)
    case setReceiver(MemberID)
    case setSplitMode(ExpenseFormUiState.SplitMode)
    case setCustomMode(ExpenseFormUiState.CustomMode)
    case toggleParticipant(MemberID)
    case setOnePerson(MemberID)
    case setCustomInput(MemberID, String)
    case setNote(String)
    case showSheet(ExpenseFormUiState.Sheet)
    case dismissSheet
    case save
    case close
    case confirmDiscard
    case cancelDiscard

    /// Intents that change the form (mark it dirty).
    var editsForm: Bool {
        switch self {
        case .fxRateFocusChanged, .showSheet, .dismissSheet, .save, .close, .confirmDiscard, .cancelDiscard: false
        default: true
        }
    }
}

enum ExpenseFormUiEffect: Sendable {
    case close
    case snackbar(String)
}
