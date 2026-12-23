import SwiftUI

/// M3 list item (DESIGN "list-item"): 56pt (72pt with a subtitle), plain 24pt leading icon (on-surface-variant),
/// Body Medium title, Body Small subtitle, trailing value followed by a 22pt "›" (settings, menus).
/// `leadingTile` uses the 40pt round icon container instead of the plain icon.
public struct ListRow: View {
    public enum Tone: Sendable { case normal, danger }

    private let title: String
    private let subtitle: String?
    private let value: String?
    private let leadingIcon: String?
    private let leadingTile: Bool
    private let showsChevron: Bool
    private let tone: Tone

    public init(
        title: String, subtitle: String? = nil, value: String? = nil, leadingIcon: String? = nil, leadingTile: Bool = false,
        showsChevron: Bool = false, tone: Tone = .normal
    ) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.leadingIcon = leadingIcon
        self.leadingTile = leadingTile
        self.showsChevron = showsChevron
        self.tone = tone
    }

    public var body: some View {
        // wireframe `.row` gap 12; `.row.danger .ic` error-container tile, `.row.danger .grow` 500.
        HStack(spacing: Spacing.md) {
            if let leadingIcon {
                if leadingTile {
                    if tone == .danger {
                        Image(systemName: leadingIcon).font(.system(size: ComponentSize.iconSmall)).foregroundStyle(AppColor.error)
                            .frame(width: 40, height: 40).background(AppColor.dangerTile, in: Circle()).accessibilityHidden(true)
                    } else {
                        IconTile(leadingIcon)
                    }
                } else {
                    Image(systemName: leadingIcon)
                        .font(.system(size: ComponentSize.iconSmall))
                        .foregroundStyle(tone == .danger ? AppColor.error : AppColor.onSurfaceVariant)
                        .frame(width: ComponentSize.icon)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).typeStyle(tone == .danger ? .labelLarge : .bodyMedium)
                    .foregroundStyle(tone == .danger ? AppColor.error : AppColor.onSurface)
                if let subtitle { Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
            }
            Spacer(minLength: Spacing.sm)
            HStack(spacing: 2) {
                // `.group > .row > .m`: value in Body Small next to the 22pt chevron.
                if let value { Text(value).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1) }
                if showsChevron {
                    Image(systemName: Icon.chevronRight).font(.system(size: 15, weight: .medium)).foregroundStyle(AppColor.onSurfaceVariant)
                        .frame(width: 22)
                }
            }
        }
        .padding(.vertical, Spacing.sm)
        .frame(minHeight: subtitle == nil ? ComponentSize.listItemOneLine : ComponentSize.listItemTwoLine)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// "Tổng chi ............ 6.400.000đ" — label left, value right.
public struct KeyValueRow<Value: View>: View {
    private let label: String
    private let isEmphasized: Bool
    private let value: Value

    public init(_ label: String, isEmphasized: Bool = false, @ViewBuilder value: () -> Value) {
        self.label = label
        self.isEmphasized = isEmphasized
        self.value = value()
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            // wireframe `.row.between > .m` label (Body Small) / `.b` when emphasized.
            Text(label)
                .typeStyle(isEmphasized ? .titleSmall : .bodySmall)
                .foregroundStyle(isEmphasized ? AppColor.onSurface : AppColor.onSurfaceVariant)
            Spacer(minLength: Spacing.sm)
            value
        }
        .accessibilityElement(children: .combine)
    }
}

/// Secondary line made of icon + text items (DESIGN "Dòng phụ có biểu tượng"): 12/16 on-surface-variant, one line,
/// 14pt icons 4pt from their text, items 10pt apart, the last one truncates. Accessibility text sizes (200 %): one
/// item per line, each wrapping instead of truncating (11-adapt `.mi` wrap).
public struct IconMetaLine: View {
    public struct Item: Hashable, Sendable {
        public let icon: String
        public let text: String

        public init(icon: String, text: String) {
            self.icon = icon
            self.text = text
        }
    }

    private let items: [Item]
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ items: [Item]) { self.items = items }

    public var body: some View {
        let wraps = typeSize.isAccessibilitySize
        let layout = wraps ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                    Image(systemName: item.icon).font(.system(size: ComponentSize.iconMeta))
                    if !item.text.isEmpty { Text(item.text).lineLimit(wraps ? nil : 1) }
                }
                .fixedSize(horizontal: !wraps && index < items.count - 1, vertical: wraps)
            }
        }
        .typeStyle(.bodySmall)
        .foregroundStyle(AppColor.onSurfaceVariant)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Rows") {
    VStack {
        GroupedSection {
            ListRow(title: "Xuất dữ liệu", leadingIcon: Icon.download, showsChevron: true)
            RowDivider()
            ListRow(title: "Liên hệ hỗ trợ", subtitle: "capybanana.dev@gmail.com", leadingIcon: Icon.mail, showsChevron: true)
            RowDivider()
            ListRow(title: "Ngôn ngữ", value: "Tiếng Việt", leadingIcon: Icon.language, showsChevron: true)
            RowDivider()
            ListRow(title: "Xoá tài khoản", leadingIcon: Icon.delete, showsChevron: true, tone: .danger)
        }
        Card {
            KeyValueRow("Tổng chi", isEmphasized: true) { MoneyText("6.400.000đ", style: .figureMedium) }
            KeyValueRow("Chi trung bình/người") { MoneyText("2.133.333đ") }
            IconMetaLine([.init(icon: Icon.calendar, text: "12/12 – 14/12"), .init(icon: Icon.pin, text: "Đà Lạt, Lâm Đồng, Việt Nam")])
        }
    }
    .padding()
    .background(AppColor.contentTray)
}
