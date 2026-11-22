import CoreModel
import DesignSystem
import SwiftUI

/// Full-height currency sheet (SCR-004): search, "Thường dùng", then every ISO 4217 code A–Z.
/// Names follow the app language (`Locale.current`).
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
            SearchField(tr("common_search_currency"), text: $query)
            if query.isEmpty {
                SectionHeader(tr("common_currency_frequent"))
                list(frequent)
            }
            SectionHeader(tr("common_currency_all"))
            list(all.filter(matches))
        }
    }

    private var all: [CurrencyCode] {
        Locale.commonISOCurrencyCodes.map { CurrencyCode($0) }.sorted()
    }

    private func matches(_ code: CurrencyCode) -> Bool {
        query.isEmpty || code.rawValue.localizedCaseInsensitiveContains(query)
            || Self.name(code).localizedCaseInsensitiveContains(query)
    }

    public static func name(_ code: CurrencyCode) -> String {
        Locale.current.localizedString(forCurrencyCode: code.rawValue) ?? code.rawValue
    }

    private func list(_ codes: [CurrencyCode]) -> some View {
        GroupedSection {
            ForEach(codes, id: \.self) { code in
                Button { onSelect(code) } label: {
                    HStack(spacing: Spacing.md) {
                        Text(MoneyFormat.symbol(code)).typeStyle(.bodyStrong).frame(width: 40)
                        VStack(alignment: .leading) {
                            Text(code.rawValue).typeStyle(.bodyStrong)
                            Text(Self.name(code)).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                        }
                        Spacer()
                        RadioIndicator(isOn: code == selected)
                    }
                    .foregroundStyle(AppColor.onSurface)
                    .frame(minHeight: TouchTarget.row)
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
