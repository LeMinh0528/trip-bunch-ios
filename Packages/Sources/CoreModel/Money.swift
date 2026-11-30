/// ISO 4217 code, upper-case 3 letters.
public struct CurrencyCode: Hashable, Comparable, Sendable, Codable, CustomStringConvertible, ExpressibleByStringLiteral {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue.uppercased() }
    public init(stringLiteral value: String) { self.init(value) }
    public static func < (lhs: CurrencyCode, rhs: CurrencyCode) -> Bool { lhs.rawValue < rhs.rawValue }
    public var description: String { rawValue }

    public static let vnd: CurrencyCode = "VND"
    public static let usd: CurrencyCode = "USD"
}

/// Amount in minor units of `currency` (Data Contracts §1.2). Never Float/Double.
public struct Money: Hashable, Sendable, Codable {
    public var amount: Int64
    public var currency: CurrencyCode

    public init(_ amount: Int64, _ currency: CurrencyCode) {
        self.amount = amount
        self.currency = currency
    }

    public static func zero(_ currency: CurrencyCode) -> Money { Money(0, currency) }
    public var isZero: Bool { amount == 0 }
    public var negated: Money { Money(-amount, currency) }
}

/// "Thường dùng" currencies (SCR-004, max 5): the default currency, then other trips' base currencies (newest first),
/// then VND, USD, EUR, THB, JPY until there are 5; no duplicates.
public func frequentCurrencies(default currency: CurrencyCode?, tripCurrencies: [CurrencyCode]) -> [CurrencyCode] {
    var result: [CurrencyCode] = []
    for code in [currency].compactMap({ $0 }) + tripCurrencies + ["VND", "USD", "EUR", "THB", "JPY"]
    where !result.contains(code) && result.count < 5 {
        result.append(code)
    }
    return result
}
