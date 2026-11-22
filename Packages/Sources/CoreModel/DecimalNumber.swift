import Foundation

/// Exact decimal parsed from text (fx rate "25400", percent "33.33", shares "1.5").
/// value = mantissa / 10^scale. Never built from a Double.
public struct DecimalNumber: Hashable, Sendable, Codable, CustomStringConvertible {
    public let mantissa: Int64
    public let scale: Int

    public init(mantissa: Int64, scale: Int) {
        self.mantissa = mantissa
        self.scale = scale
    }

    public init(_ integer: Int64) { self.init(mantissa: integer, scale: 0) }

    /// Accepts "123", "-1.5", "0,25" (comma treated as decimal separator). Max 18 significant digits.
    public init?(string: String) {
        let text = string.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !text.isEmpty else { return nil }
        var negative = false
        var body = Substring(text)
        if body.first == "-" { negative = true; body = body.dropFirst() }
        let parts = body.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, let intPart = parts.first else { return nil }
        let fracPart = parts.count == 2 ? parts[1] : ""
        let digits = String(intPart) + String(fracPart)
        guard !digits.isEmpty, digits.count <= 18, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber),
              let value = Int64(digits) else { return nil }
        self.init(mantissa: negative ? -value : value, scale: fracPart.count)
    }

    /// Value rescaled to `newScale` digits; nil if precision would be lost or it overflows.
    public func mantissa(atScale newScale: Int) -> Int64? {
        if newScale == scale { return mantissa }
        if newScale > scale {
            var result = mantissa
            for _ in 0..<(newScale - scale) {
                let (m, overflow) = result.multipliedReportingOverflow(by: 10)
                if overflow { return nil }
                result = m
            }
            return result
        }
        var divisor: Int64 = 1
        for _ in 0..<(scale - newScale) { divisor *= 10 }
        return mantissa % divisor == 0 ? mantissa / divisor : nil
    }

    public var isPositive: Bool { mantissa > 0 }
    public var isZero: Bool { mantissa == 0 }

    public var description: String {
        guard scale > 0 else { return String(mantissa) }
        let sign = mantissa < 0 ? "-" : ""
        var digits = String(mantissa.magnitude)
        if digits.count <= scale { digits = String(repeating: "0", count: scale - digits.count + 1) + digits }
        let cut = digits.index(digits.endIndex, offsetBy: -scale)
        var frac = String(digits[cut...])
        while frac.hasSuffix("0") { frac.removeLast() }
        return sign + digits[..<cut] + (frac.isEmpty ? "" : "." + frac)
    }
}

