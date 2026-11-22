import CoreModel

public enum MoneyError: Error, Equatable, Sendable {
    case noParticipants
    case negativeAmount
    case overflow
    case invalidRate
    /// Σ exact amounts ≠ expense amount.
    case exactSumMismatch(sum: Int64)
    /// Σ percent ≠ 100; `sumHundredths` is the sum ×100 (e.g. 9500 = 95%).
    case percentSumNot100(sumHundredths: Int64)
    case percentTooPrecise
    case sharesNotHalfSteps
    case sharesSumZero
    /// Σ payers ≠ expense amount.
    case payerSumMismatch(sum: Int64)
}
