import SwiftUI

/// Filter / choice chip (DESIGN "Chips"): white pill, teal when selected, optional trailing icon (▾ or ×).
public struct Chip: View {
    private let title: String
    private let isSelected: Bool
    private let leadingIcon: String?
    private let trailingIcon: String?
    private let action: () -> Void

    public init(
        _ title: String, isSelected: Bool = false, leadingIcon: String? = nil, trailingIcon: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.leadingIcon = leadingIcon
        self.trailingIcon = trailingIcon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                if let leadingIcon { Image(systemName: leadingIcon).imageScale(.small) }
                Text(title).typeStyle(isSelected ? .label : .caption).lineLimit(1)
                if let trailingIcon { Image(systemName: trailingIcon).imageScale(.small) }
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: 32)
            .foregroundStyle(isSelected ? AppColor.onPrimary : AppColor.onSurface)
            .background(isSelected ? AppColor.primary : AppColor.surface, in: Capsule())
            .overlay { if !isSelected { Capsule().stroke(AppColor.outline, lineWidth: 1) } }
            .frame(minHeight: TouchTarget.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Small pill label (DESIGN "Tag"): role, status, "placeholder", "Chuyển tiền"…
public struct Tag: View {
    public enum Style: Sendable {
        case neutral, warning, danger, success
        /// Translucent white inside the teal band.
        case onBand
    }

    private let text: String
    private let icon: String?
    private let style: Style

    public init(_ text: String, icon: String? = nil, style: Style = .neutral) {
        self.text = text
        self.icon = icon
        self.style = style
    }

    public var body: some View {
        HStack(spacing: 3) {
            if let icon { Image(systemName: icon).imageScale(.small) }
            Text(text).typeStyle(.micro).lineLimit(1)
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, 2)
        .foregroundStyle(colors.foreground)
        .background(colors.background, in: Capsule())
    }

    private var colors: (background: Color, foreground: Color) {
        switch style {
        case .neutral: (AppColor.primaryContainer, AppColor.onPrimaryContainer)
        case .warning: (AppColor.warningContainer, AppColor.onWarningContainer)
        case .danger: (AppColor.negativeContainer, AppColor.negative)
        case .success: (AppColor.primaryContainer, AppColor.positive)
        case .onBand: (Color.white.opacity(0.16), AppColor.onPrimary)
        }
    }
}

/// Red count pill (pending join requests on the Members tab); inverted inside the band.
public struct CountBadge: View {
    private let count: Int
    private let isOnBand: Bool

    public init(_ count: Int, isOnBand: Bool = false) {
        self.count = count
        self.isOnBand = isOnBand
    }

    public var body: some View {
        Text(String(count))
            .font(.system(size: 11, weight: .bold))
            .padding(.horizontal, 6)
            .frame(minWidth: 18, minHeight: 18)
            .foregroundStyle(isOnBand ? AppColor.primary : Color.white)
            .background(isOnBand ? Color.white : AppColor.negative, in: Capsule())
    }
}

#Preview("Chips & tags") {
    VStack(alignment: .leading, spacing: Spacing.md) {
        HStack { Chip("Tất cả", isSelected: true) {}; Chip("Danh mục", trailingIcon: Icon.chevronDown) {}; Chip("Có tôi") {} }
        HStack { Tag("Owner"); Tag("tạm tính", style: .warning); Tag("Bị từ chối", icon: Icon.alert, style: .danger); Tag("Đã chuyển", icon: Icon.check, style: .success) }
        HStack { CountBadge(2); CountBadge(1, isOnBand: true).padding(4).background(AppColor.primary) }
    }
    .padding()
}
