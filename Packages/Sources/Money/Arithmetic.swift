import CoreModel

/// Exact integer helpers on 128-bit intermediates (`multipliedFullWidth`), no floating point.
enum Arithmetic {
    /// floor(a·b / c) with remainder. nil when the quotient does not fit 64 bits or c == 0.
    static func mulDiv(_ a: UInt64, _ b: UInt64, _ c: UInt64) -> (quotient: UInt64, remainder: UInt64)? {
        guard c > 0 else { return nil }
        let product = a.multipliedFullWidth(by: b)
        guard product.high < c else { return nil }
        return c.dividingFullWidth(product)
    }

    /// q rounded half-to-even given remainder r of a division by d.
    static func roundHalfEven(quotient q: UInt64, remainder r: UInt64, divisor d: UInt64) -> UInt64 {
        let rest = d - r
        if r > rest { return q + 1 }
        if r == rest { return q % 2 == 0 ? q : q + 1 }
        return q
    }

    static func pow10(_ n: Int) -> UInt64? {
        var result: UInt64 = 1
        for _ in 0..<max(0, n) {
            let (m, overflow) = result.multipliedReportingOverflow(by: 10)
            if overflow { return nil }
            result = m
        }
        return result
    }
}
