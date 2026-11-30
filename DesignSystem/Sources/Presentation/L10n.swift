import Foundation

/// The only way UI gets user-visible text: keys from `docs/design-system/localization.json`,
/// compiled into `Presentation/Resources/Localizable.xcstrings` by `scripts/gen_strings.py`.
/// ICU MessageFormat is formatted here: `{name}`, `{n, plural, =0 {…} one {…} other {# …}}` and
/// `{x, select, a {…} other {…}}` (nested). `tr("iti_day_label", ["n": "2"])` → "Ngày 2".
/// ponytail: plural categories are `=N`, `one` (n == 1) and `other` only — enough for vi and en; use CLDR rules
/// (`NSLocalizedString` + stringsdict) when a language with more categories ships.
public func tr(_ key: String, _ args: [String: String] = [:]) -> String {
    let text = Bundle.module.localizedString(forKey: key, value: key, table: "Localizable")
    return ICUMessage.format(text, args)
}

/// The app language (per-app language, resolved by the String Catalog) and the locale numbers and dates follow —
/// never the device region (DESIGN "The Locale Format Rule": vi `635.000đ` · `$25,00`; en `635,000₫` · `$25.00`).
public enum AppLanguage {
    /// "vi" or "en": the catalog localization the system picked for this launch.
    public static let code: String = Bundle.module.preferredLocalizations.first.map { $0.hasPrefix("en") ? "en" : "vi" } ?? "vi"
    public static var isEnglish: Bool { code == "en" }
    /// Grouping / decimal separators and month names of the app language.
    public static let locale = Locale(identifier: isEnglish ? "en_US" : "vi_VN")
}

enum ICUMessage {
    static func format(_ message: String, _ args: [String: String]) -> String {
        format(Array(message), args, pound: nil)
    }

    private static func format(_ chars: [Character], _ args: [String: String], pound: String?) -> String {
        var out = ""
        var index = 0
        while index < chars.count {
            let char = chars[index]
            if char == "{", let end = matchingBrace(chars, from: index) {
                out += argument(Array(chars[(index + 1)..<end]), args)
                index = end + 1
            } else if char == "#", let pound {
                out += pound
                index += 1
            } else {
                out.append(char)
                index += 1
            }
        }
        return out
    }

    /// `name` → value; `name, plural|select, cases…` → the chosen case, formatted.
    private static func argument(_ body: [Character], _ args: [String: String]) -> String {
        let parts = String(body).split(separator: ",", maxSplits: 2, omittingEmptySubsequences: false)
        let name = parts[0].trimmingCharacters(in: .whitespaces)
        guard parts.count == 3 else { return args[name] ?? "{\(name)}" }
        let kind = parts[1].trimmingCharacters(in: .whitespaces)
        let cases = parseCases(Array(parts[2]))
        let value = args[name] ?? ""
        let chosen: [Character]?
        switch kind {
        case "plural":
            let number = Int(value)
            chosen = cases["=\(value)"] ?? (number == 1 ? cases["one"] : nil) ?? cases["other"]
            return chosen.map { format($0, args, pound: value) } ?? value
        default:
            chosen = cases[value] ?? cases["other"]
            return chosen.map { format($0, args, pound: nil) } ?? value
        }
    }

    /// `a {…} other {…}` → ["a": …, "other": …].
    private static func parseCases(_ chars: [Character]) -> [String: [Character]] {
        var cases: [String: [Character]] = [:]
        var selector = ""
        var index = 0
        while index < chars.count {
            let char = chars[index]
            if char == "{", let end = matchingBrace(chars, from: index) {
                cases[selector.trimmingCharacters(in: .whitespaces)] = Array(chars[(index + 1)..<end])
                selector = ""
                index = end + 1
            } else {
                selector.append(char)
                index += 1
            }
        }
        return cases
    }

    private static func matchingBrace(_ chars: [Character], from start: Int) -> Int? {
        var depth = 0
        for index in start..<chars.count {
            if chars[index] == "{" { depth += 1 }
            if chars[index] == "}" {
                depth -= 1
                if depth == 0 { return index }
            }
        }
        return nil
    }
}

#if DEBUG
/// Self-check of the ICU subset against the real catalog messages (runs once in debug builds, see `#Preview`).
enum ICUMessageCheck {
    static func run() {
        assert(ICUMessage.format("Ngày {n}", ["n": "2"]) == "Ngày 2")
        let select = "{n, select, 1 {Mục này} 2 {Hai mục} other {{n} mục}} vào nhóm"
        assert(ICUMessage.format(select, ["n": "1"]) == "Mục này vào nhóm")
        assert(ICUMessage.format(select, ["n": "5"]) == "5 mục vào nhóm")
        let plural = "{days, plural, one {1 ngày} other {# ngày · {nights} đêm}}"
        assert(ICUMessage.format(plural, ["days": "1"]) == "1 ngày")
        assert(ICUMessage.format(plural, ["days": "3", "nights": "2"]) == "3 ngày · 2 đêm")
        let exact = "{count, plural, =0 {Không} other {# thay đổi}}"
        assert(ICUMessage.format(exact, ["count": "0"]) == "Không")
        assert(ICUMessage.format(exact, ["count": "4"]) == "4 thay đổi")
        assert(ICUMessage.format("{direction, select, sent {Đã chuyển cho {name}} other {Đã nhận từ {name}}}",
                                 ["direction": "sent", "name": "Lan"]) == "Đã chuyển cho Lan")
    }
}
#endif
