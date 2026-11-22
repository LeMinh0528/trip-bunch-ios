import CoreModel
import Foundation
import Money

public struct ExpenseShare: Sendable, Equatable {
    public let memberId: MemberID
    /// What the user typed for percent / shares / exact splits.
    public let inputValue: DecimalNumber?
    public let amount: Int64
    public let amountBase: Int64

    public init(memberId: MemberID, inputValue: DecimalNumber? = nil, amount: Int64, amountBase: Int64) {
        self.memberId = memberId
        self.inputValue = inputValue
        self.amount = amount
        self.amountBase = amountBase
    }
}

/// Where the fx rate of a foreign-currency expense came from (SCR-011).
public enum FxSource: Sendable, Equatable {
    case sameCurrency
    case trip
    case reference(LocalDate)
    case manual
}

public struct Expense: Identifiable, Sendable, Equatable {
    public let id: ExpenseID
    public let tripId: TripID
    public var kind: ExpenseKind
    public var title: String
    public var amount: Money
    public var fxRate: DecimalNumber
    public var fxSource: FxSource
    public var amountBase: Int64
    /// nil for transfers.
    public var category: ExpenseCategory?
    public var spentAt: Date
    public var splitMethod: SplitMethod
    public var payers: [ExpenseShare]
    public var splits: [ExpenseShare]
    public var note: String?
    public var createdBy: MemberID
    public var version: Int
    public var syncStatus: SyncStatus
    public var rejectReason: RejectReason?

    public init(
        id: ExpenseID, tripId: TripID, kind: ExpenseKind, title: String, amount: Money, fxRate: DecimalNumber,
        fxSource: FxSource, amountBase: Int64, category: ExpenseCategory?, spentAt: Date, splitMethod: SplitMethod,
        payers: [ExpenseShare], splits: [ExpenseShare], note: String?, createdBy: MemberID, version: Int = 1,
        syncStatus: SyncStatus = .synced, rejectReason: RejectReason? = nil
    ) {
        self.id = id
        self.tripId = tripId
        self.kind = kind
        self.title = title
        self.amount = amount
        self.fxRate = fxRate
        self.fxSource = fxSource
        self.amountBase = amountBase
        self.category = category
        self.spentAt = spentAt
        self.splitMethod = splitMethod
        self.payers = payers
        self.splits = splits
        self.note = note
        self.createdBy = createdBy
        self.version = version
        self.syncStatus = syncStatus
        self.rejectReason = rejectReason
    }

    public var isTransfer: Bool { kind == .transfer }

    /// Base-currency delta of `member` (paid − share): "Bạn: +x / −y".
    public func paidBase(by member: MemberID) -> Int64 { payers.filter { $0.memberId == member }.reduce(0) { $0 + $1.amountBase } }
    public func shareBase(of member: MemberID) -> Int64 { splits.filter { $0.memberId == member }.reduce(0) { $0 + $1.amountBase } }
    public func involves(_ member: MemberID) -> Bool {
        payers.contains { $0.memberId == member } || splits.contains { $0.memberId == member }
    }

    public var ledger: LedgerExpense {
        LedgerExpense(
            payersBase: Dictionary(payers.map { ($0.memberId, $0.amountBase) }, uniquingKeysWith: +),
            splitsBase: Dictionary(splits.map { ($0.memberId, $0.amountBase) }, uniquingKeysWith: +)
        )
    }
}

/// Form state that the domain can validate and compute (SCR-011).
public struct ExpenseDraft: Sendable, Equatable {
    public var kind: ExpenseKind
    public var title: String
    public var amount: Money
    /// Required when `amount.currency` ≠ base.
    public var fxRate: DecimalNumber?
    public var fxSource: FxSource
    public var category: ExpenseCategory
    public var spentAt: Date
    /// Expense: payers with amounts (Σ = amount). Transfer: exactly one ("Người đưa").
    public var payers: [MemberID: Int64]
    /// Expense: how to split. Transfer: `.equal([receiver])`.
    public var split: SplitInput
    public var note: String

    public init(
        kind: ExpenseKind = .expense, title: String = "", amount: Money, fxRate: DecimalNumber? = nil,
        fxSource: FxSource = .sameCurrency, category: ExpenseCategory = .food, spentAt: Date = Date(),
        payers: [MemberID: Int64] = [:], split: SplitInput, note: String = ""
    ) {
        self.kind = kind
        self.title = title
        self.amount = amount
        self.fxRate = fxRate
        self.fxSource = fxSource
        self.category = category
        self.spentAt = spentAt
        self.payers = payers
        self.split = split
        self.note = note
    }
}

public struct ExpenseRevision: Sendable, Equatable, Identifiable {
    public let version: Int
    public let actorName: String
    public let createdAt: Date
    /// Field → (old, new) display values, e.g. "amount": ("20 USD", "25 USD").
    public let changes: [Change]

    public struct Change: Sendable, Equatable {
        public let field: String
        public let old: String
        public let new: String
        public init(field: String, old: String, new: String) {
            self.field = field
            self.old = old
            self.new = new
        }
    }

    public init(version: Int, actorName: String, createdAt: Date, changes: [Change]) {
        self.version = version
        self.actorName = actorName
        self.createdAt = createdAt
        self.changes = changes
    }

    public var id: Int { version }
}
