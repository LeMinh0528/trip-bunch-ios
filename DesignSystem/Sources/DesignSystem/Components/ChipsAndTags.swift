import SwiftUI

/// Filter chip (wireframe `.chip`): 32pt pill, 14pt sides, outline-variant border, Label Large on-surface-variant,
/// 16pt icons; selected (`.chip.on`): primary fill, on-primary text, leading ✓ 18pt, 10pt leading padding.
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
        let shape = Capsule()
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                if isSelected {
                    Image(systemName: Icon.check).font(.system(size: ComponentSize.iconButtonLabel, weight: .medium))
                } else if let leadingIcon {
                    Image(systemName: leadingIcon).font(.system(size: ComponentSize.iconChip))
                }
                Text(title).typeStyle(.labelLarge).lineLimit(1)
                if let trailingIcon { Image(systemName: trailingIcon).font(.system(size: ComponentSize.iconChip)) }
            }
            .padding(.leading, isSelected || leadingIcon != nil ? 10 : 14)
            .padding(.trailing, 14)
            .frame(minHeight: ComponentSize.chip)
            .foregroundStyle(isSelected ? AppColor.onPrimary : AppColor.onSurfaceVariant)
            .background(isSelected ? AppColor.primary : Color.clear, in: shape)
            .overlay { if !isSelected { shape.strokeBorder(AppColor.outlineVariant, lineWidth: 1) } }
            .frame(minHeight: TouchTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Status label, not tappable (DESIGN "Tag"): 24pt, 8pt corners, Label Medium; neutral secondary-container,
/// warning warning-container, danger (rejected) error-container. `isCompact`: the 20pt / 11pt variant beside a
/// trip name.
public struct Tag: View {
    public enum Style: Sendable {
        case neutral, warning, danger, success
        /// On the header band (trip sync count): surface-container-high on the white band.
        case onBand
    }

    private let text: String
    private let icon: String?
    private let style: Style
    private let isCompact: Bool

    public init(_ text: String, icon: String? = nil, style: Style = .neutral, isCompact: Bool = false) {
        self.text = text
        self.icon = icon
        self.style = style
        self.isCompact = isCompact
    }

    public var body: some View {
        HStack(spacing: Spacing.xs) {
            if let icon { Image(systemName: icon).font(.system(size: isCompact ? 12 : ComponentSize.iconChip)) }
            Text(text).typeStyle(isCompact ? .labelSmall : .labelMedium).lineLimit(1)
        }
        .padding(.horizontal, isCompact ? 6 : Spacing.sm)
        .frame(minHeight: isCompact ? 20 : 24)
        .foregroundStyle(colors.foreground)
        .background(colors.background, in: RoundedRectangle(cornerRadius: Radius.sm))
    }

    private var colors: (background: Color, foreground: Color) {
        switch style {
        case .neutral: (AppColor.secondaryContainer, AppColor.onSecondaryContainer)
        case .warning: (AppColor.warningContainer, AppColor.onWarningContainer)
        case .danger: (AppColor.errorContainer, AppColor.onErrorContainer)
        case .success: (AppColor.successContainer, AppColor.onSuccessContainer)
        case .onBand: (AppColor.surfaceContainerHigh, AppColor.onSurface)
        }
    }
}

/// Trip status chip (`component.statusChip`, wireframe `.stc`): 22pt pill, 6pt dot in the text colour, 12/18 500.
/// go = Đang diễn ra, up = Sắp tới, calc = Đang tính tiền, arc = Đã kết thúc / Đã lưu trữ.
public struct TripStatusChip: View {
    public enum Kind: Sendable { case go, up, calc, arc }

    private typealias S = Tokens.Component.StatusChip
    private let text: String
    private let kind: Kind

    public init(_ text: String, kind: Kind) {
        self.text = text
        self.kind = kind
    }

    public var body: some View {
        let (fill, ink): (Color, Color) = switch kind {
        case .go: (AppColor.successContainer, AppColor.onSuccessContainer)
        case .up: (AppColor.primaryContainer, AppColor.onPrimaryContainer)
        case .calc: (AppColor.warningContainer, AppColor.onWarningContainer)
        case .arc: (AppColor.surfaceContainerHigh, AppColor.onSurfaceVariant)
        }
        HStack(spacing: S.gap) {
            Circle().frame(width: S.dot, height: S.dot).accessibilityHidden(true)
            Text(text).typeFace(.labelMedium, size: S.labelSize, lineHeight: S.labelLine).lineLimit(1)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, S.paddingH)
        .frame(minHeight: S.height)
        .background(fill, in: Capsule())
    }
}

/// M3 badge (DESIGN "badge"): 16pt, full radius, error / on-error, Label Small.
public struct CountBadge: View {
    private let count: Int

    /// `isOnBand` is kept for callers; the M3 badge looks the same on the band.
    public init(_ count: Int, isOnBand: Bool = false) { self.count = count }

    public var body: some View {
        Text(String(count))
            .typeStyle(.labelSmall)
            .padding(.horizontal, Spacing.xs)
            .frame(minWidth: 16, minHeight: 16)
            .foregroundStyle(AppColor.onError)
            .background(AppColor.error, in: Capsule())
    }
}

#Preview("Chips & tags") {
    VStack(alignment: .leading, spacing: Spacing.md) {
        HStack { Chip("Tất cả", isSelected: true) {}; Chip("Danh mục", trailingIcon: Icon.chevronDown) {}; Chip("Có tôi") {} }
        HStack { Tag("Trưởng nhóm"); Tag("tạm tính", style: .warning); Tag("Bị từ chối", icon: Icon.alert, style: .danger) }
        HStack { Tag("Sau 1.0.0", style: .warning, isCompact: true); CountBadge(2) }
        HStack { TripStatusChip("Đang diễn ra", kind: .go); TripStatusChip("Sắp tới", kind: .up) }
        HStack { TripStatusChip("Đang tính tiền", kind: .calc); TripStatusChip("Đã kết thúc", kind: .arc) }
    }
    .padding()
    .background(AppColor.contentTray)
}
