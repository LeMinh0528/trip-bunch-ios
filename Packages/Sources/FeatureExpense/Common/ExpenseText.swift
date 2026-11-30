import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import Foundation
import ItineraryDomain
import TripDomain

/// Presentation strings shared by the expense screens (formatting only, no business rules).
enum ExpenseText {
    /// Day header of the expense list: "Hôm nay · 13/12", "Hôm qua · 12/12", else "T6 11/12".
    static func dayTitle(_ date: LocalDate, today: LocalDate) -> String {
        let dayMonth = DateText.dayMonth(date)
        if date == today { return tr("ext_group_today", ["date": dayMonth]) }
        if date == today.adding(days: -1) { return tr("ext_group_yesterday", ["date": dayMonth]) }
        return tr("ext_group_day", ["weekday": DateText.weekdayShort(date), "date": dayMonth])
    }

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
        // Payers by amount desc, then name A–Z: "Minh trả", "Minh, Lan trả", "Minh + 2 người trả" (FR-EXP-20).
        let names = expense.payers
            .map { (name: name($0.memberId, in: members), amount: $0.amountBase) }
            .sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.name < $1.name }
            .map(\.name)
        let category = (expense.category ?? .other).label
        switch names.count {
        case 0, 1: return tr("ext_row_meta", ["category": category, "payer": names.first ?? payer])
        case 2: return tr("ext_row_meta_two_payers", ["category": category, "payer1": names[0], "payer2": names[1]])
        default: return tr("ext_row_meta_many_payers", ["category": category, "payer": names[0], "n": String(names.count - 1)])
        }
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

enum PlannedBudgetText {
    /// "Ghi chi" prefill: "{place} · {label}" or the budget item name; line total in its currency (FR-MAP-23).
    static func prefill(_ line: PlannedBudget.Line) -> ExpensePrefill {
        let title = line.kind == .budgetItem || line.cost.label == nil
            ? line.placeName
            : tr("common_dot_join", ["a": line.placeName, "b": line.cost.label ?? ""])
        return ExpensePrefill(
            title: title, amount: line.lineTotal, category: line.kind == .budgetItem ? .other : line.category
        )
    }
}
