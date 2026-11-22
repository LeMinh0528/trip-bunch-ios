import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import Foundation
import TripDomain

/// Presentation strings shared by the expense screens (formatting only, no business rules).
enum ExpenseText {
    static func name(_ id: MemberID, in members: [TripMember]) -> String {
        members.first { $0.id == id }?.displayName ?? ""
    }

    /// "Đồ ăn · Minh trả" / "Lan → Minh".
    static func meta(_ expense: Expense, members: [TripMember]) -> String {
        let payer = expense.payers.first.map { name($0.memberId, in: members) } ?? ""
        if expense.isTransfer {
            let receiver = expense.splits.first.map { name($0.memberId, in: members) } ?? ""
            return tr("ext_transfer_meta", ["from": payer, "to": receiver])
        }
        return tr("common_dot_join", [
            "a": (expense.category ?? .other).label, "b": tr("ext_row_paid_by", ["name": payer]),
        ])
    }

    /// "Bạn: +x / −y" (base currency), nil when the user is not involved.
    static func myDelta(_ expense: Expense, me: MemberID, base: CurrencyCode) -> String? {
        let paid = expense.paidBase(by: me)
        let share = expense.shareBase(of: me)
        let x = MoneyFormat.string(Money(paid, base))
        let y = MoneyFormat.string(Money(share, base))
        switch (paid != 0, share != 0) {
        case (true, true): return tr("ext_row_my_delta", ["x": x, "y": y])
        case (true, false): return tr("ext_row_my_paid", ["x": x])
        case (false, true): return tr("ext_row_my_share", ["y": y])
        case (false, false): return nil
        }
    }

    /// Display name with "(bạn)" for the current user.
    static func displayName(_ member: TripMember) -> String {
        member.isMe ? "\(member.displayName) \(tr("common_you_suffix"))" : member.displayName
    }
}
