import SwiftUI

/// Standard ≥ 48pt row: optional icon tile, title + subtitle, trailing value and chevron (settings, menus).
public struct ListRow: View {
    public enum Tone: Sendable { case normal, danger }

    private let title: String
    private let subtitle: String?
    private let value: String?
    private let leadingIcon: String?
    private let showsChevron: Bool
    private let tone: Tone

    public init(
        title: String, subtitle: String? = nil, value: String? = nil, leadingIcon: String? = nil,
        showsChevron: Bool = false, tone: Tone = .normal
    ) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.leadingIcon = leadingIcon
        self.showsChevron = showsChevron
        self.tone = tone
    }

    public var body: some View {
        HStack(spacing: Spacing.md) {
            if let leadingIcon {
                IconTile(leadingIcon, tint: tone == .danger ? AppColor.negative : AppColor.onPrimaryContainer)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).typeStyle(.body).foregroundStyle(tone == .danger ? AppColor.negative : AppColor.onSurface)
                if let subtitle { Text(subtitle).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
            }
            Spacer(minLength: Spacing.sm)
            if let value { Text(value).typeStyle(.body).foregroundStyle(AppColor.onSurfaceMuted).lineLimit(1) }
            if showsChevron {
                Image(systemName: Icon.chevronRight).font(.footnote.weight(.semibold)).foregroundStyle(AppColor.onSurfaceMuted)
            }
        }
        .frame(minHeight: TouchTarget.row)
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
            Text(label)
                .typeStyle(isEmphasized ? .bodyStrong : .body)
                .foregroundStyle(isEmphasized ? AppColor.onSurface : AppColor.onSurfaceMuted)
            Spacer(minLength: Spacing.sm)
            value
        }
        .frame(minHeight: 32)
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
            ListRow(title: "Xoá tài khoản", leadingIcon: Icon.delete, showsChevron: true, tone: .danger)
        }
        Card {
            KeyValueRow("Tổng chi", isEmphasized: true) { MoneyText("6.400.000đ", style: .bodyStrong) }
            KeyValueRow("Chi trung bình/người") { MoneyText("2.133.333đ") }
        }
    }
    .padding()
    .background(AppColor.background)
}
