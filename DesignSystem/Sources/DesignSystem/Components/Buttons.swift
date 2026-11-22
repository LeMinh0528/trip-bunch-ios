import SwiftUI

/// Full-width primary action (DESIGN "Primary"): teal fill, white bold text.
public struct PrimaryButton: View {
    private let title: String
    private let icon: String?
    private let isLoading: Bool
    private let action: () -> Void

    public init(_ title: String, icon: String? = nil, isLoading: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.isLoading = isLoading
        self.action = action
    }

    public var body: some View {
        Button(action: action) { ButtonLabel(title: title, icon: icon, isLoading: isLoading) }
            .buttonStyle(FilledButtonStyle(background: AppColor.primary, foreground: AppColor.onPrimary))
            .disabled(isLoading)
    }
}

/// White button with hairline stroke (DESIGN "Secondary").
public struct SecondaryButton: View {
    private let title: String
    private let icon: String?
    private let action: () -> Void

    public init(_ title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) { ButtonLabel(title: title, icon: icon, isLoading: false) }
            .buttonStyle(FilledButtonStyle(background: AppColor.surface, foreground: AppColor.onSurface, stroke: AppColor.outline))
    }
}

/// Teal-mist button (DESIGN "Ghost").
public struct GhostButton: View {
    private let title: String
    private let icon: String?
    private let action: () -> Void

    public init(_ title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) { ButtonLabel(title: title, icon: icon, isLoading: false) }
            .buttonStyle(FilledButtonStyle(background: AppColor.primaryContainer, foreground: AppColor.onPrimaryContainer))
    }
}

/// Inline compact button (DESIGN "Small"): "Sao chép", "Duyệt", "Ghi chi"…
public struct SmallButton: View {
    public enum Kind: Sendable { case primary, secondary, ghost }

    private let title: String
    private let icon: String?
    private let kind: Kind
    private let action: () -> Void

    public init(_ title: String, icon: String? = nil, kind: Kind = .ghost, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.kind = kind
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                if let icon { Image(systemName: icon).imageScale(.small) }
                Text(title).typeStyle(.label)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 6)
            .frame(minHeight: 32)
        }
        .buttonStyle(SmallButtonStyle(kind: kind))
    }
}

/// "Tiếp tục với Google" — white, Google-branded (follows Google's display guidance).
public struct GoogleButton: View {
    private let title: String
    private let isLoading: Bool
    private let action: () -> Void

    public init(_ title: String, isLoading: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isLoading = isLoading
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                if isLoading {
                    ProgressView()
                } else {
                    // TODO(setup): replace with the official Google "G" asset from the GoogleSignIn SDK.
                    Text(verbatim: "G").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.blue)
                }
                Text(title).typeStyle(.bodyStrong)
            }
            .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
        }
        .buttonStyle(FilledButtonStyle(background: Color.white, foreground: Color.black.opacity(0.8), stroke: AppColor.outline))
        .disabled(isLoading)
    }
}

struct ButtonLabel: View {
    let title: String
    let icon: String?
    let isLoading: Bool

    var body: some View {
        HStack(spacing: Spacing.sm) {
            if isLoading {
                ProgressView().tint(AppColor.onPrimary)
            } else if let icon {
                Image(systemName: icon)
            }
            Text(title).typeStyle(.bodyStrong).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
        .padding(.horizontal, Spacing.lg)
    }
}

struct FilledButtonStyle: ButtonStyle {
    let background: Color
    let foreground: Color
    var stroke: Color?
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .background(background, in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay {
                if let stroke { RoundedRectangle(cornerRadius: Radius.md).stroke(stroke, lineWidth: 1) }
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
    }
}

struct SmallButtonStyle: ButtonStyle {
    let kind: SmallButton.Kind
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let (background, foreground): (Color, Color) = switch kind {
        case .primary: (AppColor.primary, AppColor.onPrimary)
        case .secondary: (AppColor.surface, AppColor.onSurface)
        case .ghost: (AppColor.primaryContainer, AppColor.onPrimaryContainer)
        }
        return configuration.label
            .foregroundStyle(foreground)
            .background(background, in: RoundedRectangle(cornerRadius: Radius.icon))
            .overlay {
                if kind == .secondary { RoundedRectangle(cornerRadius: Radius.icon).stroke(AppColor.outline, lineWidth: 1) }
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
    }
}

#Preview("Buttons") {
    VStack(spacing: Spacing.md) {
        PrimaryButton("Tạo trip", icon: Icon.add) {}
        PrimaryButton("Đang lưu", isLoading: true) {}
        SecondaryButton("Xuất CSV", icon: Icon.spreadsheet) {}
        GhostButton("Để sau") {}
        HStack { SmallButton("Duyệt", kind: .primary) {}; SmallButton("Từ chối") {}; SmallButton("Sửa", kind: .secondary) {} }
        GoogleButton("Tiếp tục với Google") {}
        PrimaryButton("Disabled") {}.disabled(true)
    }
    .padding()
    .background(AppColor.background)
}
