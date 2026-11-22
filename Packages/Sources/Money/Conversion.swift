import CoreModel

/// amount_base = round_half_even(amount × rate × 10^(exp_base − exp_cur)) (Data Contracts §5.4.2).
public enum Conversion {
    public static func toBase(
        amount: Int64, currency: CurrencyCode, base: CurrencyCode, rate: DecimalNumber
    ) throws -> Int64 {
        guard rate.mantissa > 0 else { throw MoneyError.invalidRate }
        let shift = Currency.exponent(base) - Currency.exponent(currency)
        guard let up = Arithmetic.pow10(max(0, shift)),
              let down = Arithmetic.pow10(max(0, -shift)),
              let rateDenominator = Arithmetic.pow10(rate.scale) else { throw MoneyError.overflow }
        let (numerator, overflowNum) = UInt64(rate.mantissa).multipliedReportingOverflow(by: up)
        let (denominator, overflowDen) = rateDenominator.multipliedReportingOverflow(by: down)
        guard !overflowNum, !overflowDen,
              let division = Arithmetic.mulDiv(amount.magnitude, numerator, denominator) else { throw MoneyError.overflow }
        let rounded = Arithmetic.roundHalfEven(
            quotient: division.quotient, remainder: division.remainder, divisor: denominator
        )
        guard rounded <= UInt64(Int64.max) else { throw MoneyError.overflow }
        return amount < 0 ? -Int64(rounded) : Int64(rounded)
    }
}
