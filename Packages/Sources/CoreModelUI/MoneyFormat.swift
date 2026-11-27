import CoreModel
import DesignSystem
import Foundation
import Money

/// Final step money → text (CODING_RULES §6.1): integer arithmetic only, grouping by the app language
/// (`AppLanguage.locale`, not the device region): vi "350.000đ" · "$25,00", en "350,000₫" · "$25.00"; never abbreviated.
public enum MoneyFormat {
    public enum Sign: Sendable {
        /// Expense totals: no sign.
        case none
        /// Balances and shares: "+" / "−" (U+2212); zero unsigned.
        case always
    }

    public static func string(_ money: Money, sign: Sign = .none, locale: Locale = AppLanguage.locale) -> String {
        let prefix: String = switch (sign, money.amount.signum()) {
        case (.always, 1): "+"
        case (.always, -1), (.none, -1): "\u{2212}"
        default: ""
        }
        let number = digits(minor: money.amount.magnitude, currency: money.currency, locale: locale)
        // vi "635.000đ", en "635,000₫" (DESIGN "The Signed Money Rule").
        if money.currency == .vnd { return prefix + number + (AppLanguage.isEnglish ? "₫" : "đ") }
        let symbol = symbols[money.currency.rawValue] ?? money.currency.rawValue + "\u{00A0}"
        return prefix + symbol + number
    }

    /// Number only, for amount fields ("25.00", "500.000").
    public static func number(minor: Int64, currency: CurrencyCode, locale: Locale = AppLanguage.locale) -> String {
        (minor < 0 ? "\u{2212}" : "") + digits(minor: minor.magnitude, currency: currency, locale: locale)
    }

    /// "150000" → "150.000" (locale grouping) for whole-unit amount entry; non-digits dropped.
    public static func groupedDigits(_ text: String, locale: Locale = AppLanguage.locale) -> String {
        guard let value = UInt64(text.filter(\.isNumber)) else { return "" }
        return digits(minor: value, currency: .vnd, locale: locale)
    }

    /// Plain digits for editing ("25.00" with the locale decimal separator, no grouping).
    public static func editable(minor: Int64, currency: CurrencyCode, locale: Locale = AppLanguage.locale) -> String {
        let exponent = Currency.exponent(currency)
        let divisor = pow10(exponent)
        let integer = String(minor.magnitude / divisor)
        guard exponent > 0 else { return integer }
        let fraction = String(minor.magnitude % divisor)
        return integer + (locale.decimalSeparator ?? ".") + String(repeating: "0", count: exponent - fraction.count) + fraction
    }

    private static func digits(minor: UInt64, currency: CurrencyCode, locale: Locale) -> String {
        let exponent = Currency.exponent(currency)
        let divisor = pow10(exponent)
        let grouping = locale.groupingSeparator ?? "."
        var integer = String(minor / divisor)
        var grouped = ""
        while integer.count > 3 {
            grouped = grouping + integer.suffix(3) + grouped
            integer.removeLast(3)
        }
        grouped = integer + grouped
        guard exponent > 0 else { return grouped }
        let fraction = String(minor % divisor)
        return grouped + (locale.decimalSeparator ?? ",") + String(repeating: "0", count: exponent - fraction.count) + fraction
    }

    private static func pow10(_ n: Int) -> UInt64 { (0..<n).reduce(1) { acc, _ in acc * 10 } }

    private static let symbols: [String: String] = [
        "USD": "$", "EUR": "€", "GBP": "£", "JPY": "¥", "CNY": "¥", "KRW": "₩", "THB": "฿", "AUD": "A$",
        "SGD": "S$", "HKD": "HK$", "TWD": "NT$", "MYR": "RM", "IDR": "Rp", "INR": "₹", "PHP": "₱",
    ]

    /// Symbol shown in currency pickers ("₫", "$", "A$"…).
    public static func symbol(_ code: CurrencyCode) -> String {
        code == .vnd ? "₫" : symbols[code.rawValue] ?? code.rawValue
    }
}

/// Dates and times as shown in the app. Trip data always in the trip timezone (CODING_RULES §6.1).
public enum DateText {
    private static let utc = TimeZone(identifier: "UTC") ?? .current

    /// Device locale: 12/24h follows the device setting (CODING_RULES §6.1).
    private static func style(_ timeZone: TimeZone) -> Date.FormatStyle {
        Date.FormatStyle(locale: .current, calendar: Calendar(identifier: .gregorian), timeZone: timeZone)
    }

    /// App language: month names and day order (DESIGN "The Locale Format Rule").
    private static let languageStyle = Date.FormatStyle(locale: AppLanguage.locale, calendar: Calendar(identifier: .gregorian), timeZone: utc)

    /// vi "12/12" (always dd/mm; FormatStyle gives "12-12" in some vi builds) · en "Dec 12".
    public static func dayMonth(_ date: LocalDate) -> String {
        guard AppLanguage.isEnglish else { return String(format: "%02d/%02d", date.day, date.month) }
        return date.startOfDay(in: utc).formatted(languageStyle.month(.abbreviated).day())
    }

    /// vi "12/12/2026" · en "Dec 12, 2026".
    public static func full(_ date: LocalDate) -> String {
        guard AppLanguage.isEnglish else { return String(format: "%02d/%02d/%04d", date.day, date.month, date.year) }
        return date.startOfDay(in: utc).formatted(languageStyle.month(.abbreviated).day().year())
    }

    /// Trip-card range (SCR-003 FR-17): both ends in `currentYear` → "12/12 – 14/12", otherwise full dates at both
    /// ends "28/12/2026 – 02/01/2027"; one-day trip → a single date. nil without a start date.
    public static func tripRange(_ start: LocalDate?, _ end: LocalDate?, currentYear: Int) -> String? {
        guard let start else { return nil }
        let end = end ?? start
        let sameYear = start.year == currentYear && end.year == currentYear
        let first = sameYear ? dayMonth(start) : full(start)
        guard end != start else { return first }
        let last = sameYear ? dayMonth(end) : full(end)
        return tr("common_date_range", ["start": first, "end": last])
    }

    /// "T6" / "Fri" — short weekday.
    public static func weekdayShort(_ date: LocalDate) -> String {
        // `.short`: "T2"…"CN" in vi as in the wireframes (`.abbreviated` gives "Th 2").
        date.startOfDay(in: utc).formatted(languageStyle.weekday(.short))
    }

    /// "12/12 – 14/12"; single day → "12/12"; nil without a start date (caller shows `trl_no_date`).
    public static func range(_ start: LocalDate?, _ end: LocalDate?) -> String? {
        guard let start else { return nil }
        guard let end, end != start else { return dayMonth(start) }
        return tr("common_date_range", ["start": dayMonth(start), "end": dayMonth(end)])
    }

    /// "19:30" — follows the device 12/24h setting.
    public static func time(_ instant: Date, timeZone: TimeZone) -> String {
        instant.formatted(style(timeZone).hour().minute())
    }

    /// "13/12 · 19:30".
    public static func dayMonthTime(_ instant: Date, timeZone: TimeZone) -> String {
        tr("common_dot_join", ["a": dayMonth(LocalDate(instant, in: timeZone)), "b": time(instant, timeZone: timeZone)])
    }

    /// "09:00" from minutes since midnight.
    public static func clock(minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }
}
