import SwiftUI

/// Extended FAB (DESIGN): icon + word, 56pt tall, teal with teal shadow. Main "add" on trip screens.
public struct ExtendedFab: View {
    private let title: String
    private let icon: String
    private let action: () -> Void

    public init(_ title: String, icon: String = Icon.add, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: icon).font(.system(size: 20, weight: .semibold))
                Text(title).typeStyle(.bodyStrong)
            }
            .padding(.horizontal, 20)
            .frame(height: 56)
            .foregroundStyle(AppColor.onPrimary)
            .background(AppColor.primary, in: RoundedRectangle(cornerRadius: Radius.fab))
            .fabShadow()
        }
        .buttonStyle(.plain)
    }
}

/// Round icon-only FAB (SCR-003 "+"); turns into "×" while its menu is open (45° turn, none under Reduce Motion).
public struct IconFab: View {
    private let accessibilityLabel: String
    private let isOpen: Bool
    private let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(accessibilityLabel: String, isOpen: Bool = false, action: @escaping () -> Void) {
        self.accessibilityLabel = accessibilityLabel
        self.isOpen = isOpen
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: reduceMotion && isOpen ? Icon.close : Icon.add)
                .font(.system(size: 22, weight: .semibold))
                .rotationEffect(.degrees(isOpen && !reduceMotion ? 45 : 0))
                .frame(width: 56, height: 56)
                .foregroundStyle(AppColor.onPrimary)
                .background(AppColor.primary, in: RoundedRectangle(cornerRadius: Radius.fab))
                .fabShadow()
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isOpen)
        .accessibilityLabel(accessibilityLabel)
    }
}

#Preview("FAB") {
    VStack(spacing: Spacing.xl) {
        ExtendedFab("Khoản chi") {}
        IconFab(accessibilityLabel: "Tạo hoặc tham gia trip") {}
        IconFab(accessibilityLabel: "Đóng", isOpen: true) {}
    }
    .padding()
}
