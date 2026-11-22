import CoreModel

/// One movement of base-currency money between two members.
public struct Transfer: Sendable, Equatable {
    public let from: MemberID
    public let to: MemberID
    public let amount: Int64

    public init(from: MemberID, to: MemberID, amount: Int64) {
        self.from = from
        self.to = to
        self.amount = amount
    }
}

/// Base-currency ledger lines of one expense or transfer (`kind = transfer`: payer = from, split = to).
public struct LedgerExpense: Sendable, Equatable {
    public let payersBase: [MemberID: Int64]
    public let splitsBase: [MemberID: Int64]

    public init(payersBase: [MemberID: Int64], splitsBase: [MemberID: Int64]) {
        self.payersBase = payersBase
        self.splitsBase = splitsBase
    }
}

public enum Settle {
    /// balance(m) = Σ ledger delta (paid − share) + Σ paid settlements from m − Σ paid settlements to m (§6.4.1).
    public static func balances(
        members: [MemberID], expenses: [LedgerExpense], paidSettlements: [Transfer]
    ) -> [MemberID: Int64] {
        var balance = Dictionary(uniqueKeysWithValues: members.map { ($0, Int64(0)) })
        for expense in expenses {
            for (member, paid) in expense.payersBase { balance[member, default: 0] += paid }
            for (member, share) in expense.splitsBase { balance[member, default: 0] -= share }
        }
        for settlement in paidSettlements {
            balance[settlement.from, default: 0] += settlement.amount
            balance[settlement.to, default: 0] -= settlement.amount
        }
        return balance
    }

    /// Deterministic greedy minimisation (§6.4.2): largest creditor vs largest debtor, ties → smaller member_id.
    public static func minimize(_ balances: [MemberID: Int64]) -> [Transfer] {
        func ordered(_ entries: [(MemberID, Int64)]) -> [(MemberID, Int64)] {
            entries.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }
        }
        var creditors = ordered(balances.filter { $0.value > 0 }.map { ($0.key, $0.value) })
        var debtors = ordered(balances.filter { $0.value < 0 }.map { ($0.key, -$0.value) })
        var transfers: [Transfer] = []
        // ponytail: re-sorts each round (O(n² log n)); trips are small. Switch to a heap if n grows.
        while let creditor = creditors.first, let debtor = debtors.first {
            let amount = min(creditor.1, debtor.1)
            transfers.append(Transfer(from: debtor.0, to: creditor.0, amount: amount))
            creditors[0].1 -= amount
            debtors[0].1 -= amount
            creditors = ordered(creditors.filter { $0.1 > 0 })
            debtors = ordered(debtors.filter { $0.1 > 0 })
        }
        return transfers
    }
}
