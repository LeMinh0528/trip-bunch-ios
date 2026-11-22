import CoreModel
import Foundation
import SettlementDomain
import TripDomain

struct BalanceBreakdownUiState: Equatable {
    /// Display copy of `BalanceBreakdown` (its initialisers are internal to SettlementDomain).
    struct Content: Equatable {
        let currency: CurrencyCode
        let paid: Int64
        let share: Int64
        let settledNet: Int64
        let balance: Int64
        let items: [Line]
        let settlements: [Settlement]
    }

    struct Line: Equatable, Identifiable {
        let expenseId: ExpenseID
        let title: String
        let spentAt: Date
        let kind: ExpenseKind
        let category: ExpenseCategory?
        let payerName: String?
        let paidBase: Int64
        let shareBase: Int64
        var id: ExpenseID { expenseId }
        var net: Int64 { paidBase - shareBase }
    }

    var isLoading = true
    var trip: Trip?
    var members: [TripMember] = []
    var member: TripMember?
    var content: Content?
}

extension BalanceBreakdownUiState.Content {
    init(_ breakdown: BalanceBreakdown) {
        self.init(
            currency: breakdown.baseCurrency, paid: breakdown.totals.paid, share: breakdown.totals.share,
            settledNet: breakdown.totals.settledNet, balance: breakdown.totals.balance,
            items: breakdown.items.map {
                BalanceBreakdownUiState.Line(
                    expenseId: $0.expenseId, title: $0.title, spentAt: $0.spentAt, kind: $0.kind, category: $0.category,
                    payerName: $0.payerName, paidBase: $0.paidBase, shareBase: $0.shareBase
                )
            },
            settlements: breakdown.settlements
        )
    }
}

enum BalanceBreakdownIntent {
    case openExpense(ExpenseID)
}

enum BalanceBreakdownUiEffect: Sendable {
    case openExpense(ExpenseID)
}
