import Foundation

/// The only way UI gets user-visible text: keys from `docs/design-system/localization.json`,
/// compiled into `Resources/Localizable.xcstrings` by `scripts/gen_strings.py`.
/// ICU-style placeholders are substituted by name: `tr("iti_day_label", ["n": "2"])` → "Ngày 2".
/// ponytail: no ICU plural support (only err_session_* use it, not wired in 1.0.0); add a stringsdict when needed.
public func tr(_ key: String, _ args: [String: String] = [:]) -> String {
    var text = Bundle.module.localizedString(forKey: key, value: key, table: "Localizable")
    for (name, value) in args {
        text = text.replacingOccurrences(of: "{\(name)}", with: value)
    }
    return text
}
