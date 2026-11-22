import CoreModel

/// How an expense amount is divided (Data Contracts §5.4.1). Members are ordered by member_id.
public enum SplitInput: Sendable, Equatable {
    case equal([MemberID])
    case exact([MemberID: Int64])
    /// Percent per member, ≤ 2 decimals, Σ = 100.
    case percent([MemberID: DecimalNumber])
    /// Shares per member, step 0.5, Σ > 0.
    case shares([MemberID: DecimalNumber])
}

public struct SplitLine: Sendable, Equatable {
    public let memberId: MemberID
    public let amount: Int64
    public let amountBase: Int64

    public init(memberId: MemberID, amount: Int64, amountBase: Int64) {
        self.memberId = memberId
        self.amount = amount
        self.amountBase = amountBase
    }
}

public struct ComputedExpense: Sendable, Equatable {
    public let amountBase: Int64
    public let payers: [SplitLine]
    public let splits: [SplitLine]
}

public enum Split {
    /// Splits `amount` (expense currency) between participants.
    public static func amounts(total amount: Int64, _ input: SplitInput) throws -> [MemberID: Int64] {
        guard amount >= 0 else { throw MoneyError.negativeAmount }
        switch input {
        case .equal(let members):
            guard !members.isEmpty else { throw MoneyError.noParticipants }
            return try Allocation.largestRemainder(
                total: amount, weights: Dictionary(uniqueKeysWithValues: members.map { ($0, UInt64(1)) })
            )
        case .exact(let values):
            guard !values.isEmpty else { throw MoneyError.noParticipants }
            guard values.values.allSatisfy({ $0 >= 0 }) else { throw MoneyError.negativeAmount }
            let sum = values.values.reduce(0, +)
            guard sum == amount else { throw MoneyError.exactSumMismatch(sum: sum) }
            return values
        case .percent(let values):
            guard !values.isEmpty else { throw MoneyError.noParticipants }
            var weights: [MemberID: UInt64] = [:]
            for (member, pct) in values {
                guard let hundredths = pct.mantissa(atScale: 2) else { throw MoneyError.percentTooPrecise }
                guard hundredths >= 0 else { throw MoneyError.negativeAmount }
                weights[member] = UInt64(hundredths)
            }
            let sum = Int64(weights.values.reduce(0, +))
            guard sum == 10_000 else { throw MoneyError.percentSumNot100(sumHundredths: sum) }
            return try Allocation.largestRemainder(total: amount, weights: weights)
        case .shares(let values):
            guard !values.isEmpty else { throw MoneyError.noParticipants }
            var weights: [MemberID: UInt64] = [:]
            for (member, share) in values {
                guard let tenths = share.mantissa(atScale: 1), tenths % 5 == 0 else {
                    throw MoneyError.sharesNotHalfSteps
                }
                guard tenths >= 0 else { throw MoneyError.negativeAmount }
                weights[member] = UInt64(tenths / 5)
            }
            guard weights.values.contains(where: { $0 > 0 }) else { throw MoneyError.sharesSumZero }
            return try Allocation.largestRemainder(total: amount, weights: weights)
        }
    }

    /// Full expense computation: splits in expense currency, conversion to base, then payers and splits
    /// re-allocated over `amount_base` proportionally to their amounts (§5.4.2). Keeps INV-EXP-1/2.
    public static func expense(
        amount: Int64,
        currency: CurrencyCode,
        base: CurrencyCode,
        rate: DecimalNumber,
        payers: [MemberID: Int64],
        split: SplitInput
    ) throws -> ComputedExpense {
        let payerSum = payers.values.reduce(0, +)
        guard payerSum == amount else { throw MoneyError.payerSumMismatch(sum: payerSum) }
        let splitAmounts = try amounts(total: amount, split)
        let amountBase = currency == base
            ? amount
            : try Conversion.toBase(amount: amount, currency: currency, base: base, rate: rate)
        return ComputedExpense(
            amountBase: amountBase,
            payers: try lines(payers, amount: amount, amountBase: amountBase),
            splits: try lines(splitAmounts, amount: amount, amountBase: amountBase)
        )
    }

    private static func lines(_ amounts: [MemberID: Int64], amount: Int64, amountBase: Int64) throws -> [SplitLine] {
        let base: [MemberID: Int64]
        if amount == 0 {
            base = amounts.mapValues { _ in 0 }
        } else {
            base = try Allocation.largestRemainder(total: amountBase, weights: amounts.mapValues { UInt64($0) })
        }
        return amounts.keys.sorted().map { SplitLine(memberId: $0, amount: amounts[$0] ?? 0, amountBase: base[$0] ?? 0) }
    }
}
