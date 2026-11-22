import CoreModel

/// ISO 4217 minor-unit exponents (Data Contracts §1.2). Unlisted codes use 2.
public enum Currency {
    private static let zeroDecimal: Set<String> = [
        "BIF", "CLP", "DJF", "GNF", "ISK", "JPY", "KMF", "KRW", "PYG", "RWF", "UGX", "UYI", "VND", "VUV",
        "XAF", "XOF", "XPF",
    ]
    private static let threeDecimal: Set<String> = ["BHD", "IQD", "JOD", "KWD", "LYD", "OMR", "TND"]

    public static func exponent(_ code: CurrencyCode) -> Int {
        if zeroDecimal.contains(code.rawValue) { return 0 }
        if threeDecimal.contains(code.rawValue) { return 3 }
        return 2
    }

    /// Parses user text ("25.00", "500000") into minor units of `code`; nil when it has too many decimals.
    public static func minorUnits(from text: String, currency code: CurrencyCode) -> Int64? {
        let cleaned = text.filter { $0.isNumber || $0 == "." || $0 == "," || $0 == "-" }
        guard let value = DecimalNumber(string: cleaned) else { return nil }
        return value.mantissa(atScale: exponent(code))
    }
}
