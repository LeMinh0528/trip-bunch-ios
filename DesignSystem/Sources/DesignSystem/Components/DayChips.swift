import SwiftUI

/// One day chip (DESIGN "Chip ngày"): 36pt pill, surface-container-high, 13pt on-surface-variant with the day part
/// 600; selected primary / on-primary.
public struct DayChip: View {
    private let day: String
    private let detail: String?
    private let isSelected: Bool
    private let action: () -> Void

    public init(day: String, detail: String? = nil, isSelected: Bool, action: @escaping () -> Void) {
        self.day = day
        self.detail = detail
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(day).font(TypeStyle.titleCard.font(size: Tokens.Component.DayChip.textSize + 1))
                    .foregroundStyle(isSelected ? AppColor.onPrimary : AppColor.onSurface)
                if let detail {
                    Text(detail).font(TypeStyle.bodyMedium.font(size: Tokens.Component.DayChip.textSize + 1))
                        .foregroundStyle(isSelected ? AppColor.onPrimaryMuted : AppColor.onSurfaceVariant)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(isSelected ? AppColor.primary : AppColor.surfaceContainerHigh, in: Capsule())
            .frame(minHeight: TouchTarget.minimum)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// Horizontally scrolling row of `DayChip`s that bleeds to the right edge and fades out over 40pt.
public struct DayChipRow<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) { content }
                .padding(.trailing, 40)
        }
        .mask {
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 40)
            }
        }
        .padding(.trailing, -Spacing.lg)
    }
}

#Preview("Day chips") {
    DayChipRow {
        DayChip(day: "Ngày 1", detail: "T6 12/12", isSelected: true) {}
        DayChip(day: "Ngày 2", detail: "T7 13/12", isSelected: false) {}
        DayChip(day: "Ngày 3", detail: "CN 14/12", isSelected: false) {}
        DayChip(day: "Ngày 4", detail: "T2 15/12", isSelected: false) {}
    }
    .padding()
    .background(AppColor.contentTray)
}
