import CoreModel
import DesignSystem
import SwiftUI

/// Full-height currency sheet (SCR-004): search, "Thường dùng", then every ISO 4217 code A–Z.
/// Names follow the app language (`AppLanguage.locale`).
public struct CurrencyPickerSheet: View {
    private let title: String
    private let selected: CurrencyCode
    private let frequent: [CurrencyCode]
    private let onSelect: (CurrencyCode) -> Void
    private let onClose: () -> Void
    @State private var query = ""

    public init(
        title: String, selected: CurrencyCode, frequent: [CurrencyCode] = ["VND", "USD", "EUR", "THB", "JPY"],
        onSelect: @escaping (CurrencyCode) -> Void, onClose: @escaping () -> Void
    ) {
        self.title = title
        self.selected = selected
        self.frequent = frequent
        self.onSelect = onSelect
        self.onClose = onClose
    }

    public var body: some View {
        SheetScaffold(title, onClose: onClose) {
            SearchField(tr("trf_currency_search_hint"), text: $query)
            if query.isEmpty {
                SectionHeader(tr("trf_currency_frequent"))
                list(frequent)
                SectionHeader(tr("trf_currency_all"))
                list(all)
            } else {
                // Searching: no section titles, only the matches.
                let matches = all.filter(matches)
                if matches.isEmpty {
                    Text(tr("trf_currency_no_result")).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
                        .padding(.vertical, Spacing.lg)
                } else {
                    list(matches)
                }
            }
        }
    }

    /// "Thường dùng" (SCR-004, max 5): the default currency, then other trips' base currencies (newest first), then
    /// VND, USD, EUR, THB, JPY until there are 5; no duplicates.
    public static func frequent(defaultCurrency: CurrencyCode?, tripCurrencies: [CurrencyCode]) -> [CurrencyCode] {
        var result: [CurrencyCode] = []
        for code in [defaultCurrency].compactMap({ $0 }) + tripCurrencies + ["VND", "USD", "EUR", "THB", "JPY"]
        where !result.contains(code) && result.count < 5 {
            result.append(code)
        }
        return result
    }

    private var all: [CurrencyCode] {
        Locale.commonISOCurrencyCodes.map { CurrencyCode($0) }.sorted()
    }

    private func matches(_ code: CurrencyCode) -> Bool {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        return code.rawValue.range(of: query, options: options) != nil || Self.name(code).range(of: query, options: options) != nil
    }

    public static func name(_ code: CurrencyCode) -> String {
        AppLanguage.locale.localizedString(forCurrencyCode: code.rawValue) ?? code.rawValue
    }

    private func list(_ codes: [CurrencyCode]) -> some View {
        // wireframe `.sheet .list`: bare rows (12/0 padding) with a `.cur` tile (40×32, tray colour, 12/500).
        GroupedSection(isBare: true) {
            ForEach(codes, id: \.self) { code in
                Button { onSelect(code) } label: {
                    HStack(spacing: Spacing.md) {
                        Text(MoneyFormat.symbol(code))
                            .typeStyle(.labelMedium)
                            .foregroundStyle(AppColor.onPrimaryContainer)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(width: 40, height: 32)
                            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.sm))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(code.rawValue).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                            Text(Self.name(code)).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        }
                        Spacer()
                        RadioIndicator(isOn: code == selected)
                    }
                    .padding(.vertical, Spacing.md)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(code == selected ? .isSelected : [])
                if code != codes.last { RowDivider() }
            }
        }
    }
}

#Preview("Currency") {
    CurrencyPickerSheet(title: "Tiền tệ chính", selected: "VND", onSelect: { _ in }, onClose: {})
}
