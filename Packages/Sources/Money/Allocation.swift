import CoreModel

/// Largest remainder allocation (Data Contracts §1.2, §5.4.1): ⌊total·wᵢ/W⌋, then +1 to the R entries with
/// the largest fractional part, ties → smaller member_id.
public enum Allocation {
    public static func largestRemainder(total: Int64, weights: [MemberID: UInt64]) throws -> [MemberID: Int64] {
        guard total >= 0 else { throw MoneyError.negativeAmount }
        let ordered = weights.sorted { $0.key < $1.key }
        let weightSum = try ordered.reduce(UInt64(0)) { sum, entry in
            let (next, overflow) = sum.addingReportingOverflow(entry.value)
            if overflow { throw MoneyError.overflow }
            return next
        }
        guard weightSum > 0 else { throw MoneyError.sharesSumZero }

        var result: [MemberID: Int64] = [:]
        var remainders: [(member: MemberID, remainder: UInt64)] = []
        var allocated: Int64 = 0
        for (member, weight) in ordered {
            guard let division = Arithmetic.mulDiv(UInt64(total), weight, weightSum) else { throw MoneyError.overflow }
            result[member] = Int64(division.quotient)
            allocated += Int64(division.quotient)
            remainders.append((member, division.remainder))
        }
        // Remainders share the denominator W, so integer comparison orders the fractional parts exactly.
        let leftover = Int(total - allocated)
        let winners = remainders.sorted { lhs, rhs in
            lhs.remainder != rhs.remainder ? lhs.remainder > rhs.remainder : lhs.member < rhs.member
        }.prefix(leftover)
        for winner in winners { result[winner.member, default: 0] += 1 }
        return result
    }
}
