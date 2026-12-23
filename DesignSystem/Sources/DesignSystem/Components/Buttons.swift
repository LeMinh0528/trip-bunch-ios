import SwiftUI

/// M3 button heights (DESIGN "Buttons"): 40 by default, 56 ("medium") inside `StickyFooter`.
public enum ButtonSize: Sendable {
    case regular, medium
    /// 48pt, label type: the full-width pills of the trip list empty state (`component.emptyTrips.buttonHeight`).
    case large

    var height: CGFloat {
        switch self {
        case .regular: ComponentSize.button
        case .medium: ComponentSize.buttonMedium
        case .large: Tokens.Component.EmptyTrips.buttonHeight
        }
    }
    var type: TypeStyle { self == .medium ? .titleMedium : .labelLarge }
}

extension EnvironmentValues {
    /// Set by `StickyFooter` so the screen's main action is the 56pt medium button without each screen asking.
    public var buttonSize: ButtonSize {
        get { self[ButtonSizeKey.self] }
        set { self[ButtonSizeKey.self] = newValue }
    }
}

private struct ButtonSizeKey: EnvironmentKey {
    static let defaultValue = ButtonSize.regular
}

/// Filled pill (DESIGN "button-filled"): primary / on-primary. One per screen for the main action.
public struct PrimaryButton: View {
    private let title: String
    private let icon: String?
    private let isLoading: Bool
    private let isDestructive: Bool
    private let action: () -> Void

    public init(_ title: String, icon: String? = nil, isLoading: Bool = false, isDestructive: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.isLoading = isLoading
        self.isDestructive = isDestructive
        self.action = action
    }

    public var body: some View {
        Button(action: action) { ButtonLabel(title: title, icon: icon, isLoading: isLoading) }
            .buttonStyle(PillButtonStyle(
                background: isDestructive ? AppColor.error : AppColor.primary,
                foreground: isDestructive ? AppColor.onError : AppColor.onPrimary
            ))
            .disabled(isLoading)
    }
}

/// Outlined pill (DESIGN "button-outlined"): 1pt outline-variant; primary text as in wireframe `.btn`.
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
            .buttonStyle(PillButtonStyle(background: .clear, foreground: AppColor.primary, stroke: AppColor.outlineVariant))
    }
}

/// Tonal pill (DESIGN "button-tonal"): secondary-container / on-secondary-container.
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
            .buttonStyle(PillButtonStyle(background: AppColor.secondaryContainer, foreground: AppColor.onSecondaryContainer))
    }
}

/// Text button (DESIGN "button-text"): primary label, no container, 12pt side padding, hugs its content.
public struct TextButton: View {
    private let title: String
    private let icon: String?
    private let action: () -> Void

    public init(_ title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                if let icon { Image(systemName: icon).font(.system(size: ComponentSize.iconButtonLabel)) }
                Text(title).typeStyle(.labelLarge)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: ComponentSize.button)
            .contentShape(Capsule())
        }
        .buttonStyle(PressOpacityStyle(foreground: AppColor.primary))
    }
}

/// Extra-small pill (DESIGN "button-extra-small", 32pt) for rows and app bars: "Sao chép", "Duyệt", "Ghi chi"…
public struct SmallButton: View {
    /// `primary` filled, `secondary` outlined, `ghost` tonal.
    public enum Kind: Sendable { case primary, secondary, ghost }

    private let title: String
    private let icon: String?
    private let kind: Kind
    private let isCompact: Bool
    private let action: () -> Void

    /// `isCompact`: 12pt label, 4/10 padding (~24pt pill; wireframe `.plan-amt .btn` "Ghi chi"); touch area stays 44.
    public init(_ title: String, icon: String? = nil, kind: Kind = .ghost, isCompact: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.kind = kind
        self.isCompact = isCompact
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                if let icon { Image(systemName: icon).font(.system(size: ComponentSize.iconChip)) }
                Text(title).typeStyle(isCompact ? .labelMedium : .labelLarge).lineLimit(1)
            }
            .padding(.horizontal, isCompact ? 10 : Spacing.md)
            .padding(.vertical, isCompact ? Spacing.xs : 0)
            .frame(minHeight: isCompact ? 0 : ComponentSize.buttonExtraSmall)
        }
        .buttonStyle(pillStyle)
        .frame(minHeight: TouchTarget.minimum)
    }

    private var pillStyle: PillButtonStyle {
        switch kind {
        case .primary: PillButtonStyle(background: AppColor.primary, foreground: AppColor.onPrimary)
        case .secondary: PillButtonStyle(background: .clear, foreground: AppColor.primary, stroke: AppColor.outlineVariant)
        case .ghost: PillButtonStyle(background: AppColor.secondaryContainer, foreground: AppColor.onSecondaryContainer)
        }
    }
}

/// "Tiếp tục với Google" — white pill, Google-branded (follows Google's display guidance).
public struct GoogleButton: View {
    private let title: String
    private let isLoading: Bool
    private let action: () -> Void
    @Environment(\.buttonSize) private var size

    public init(_ title: String, isLoading: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isLoading = isLoading
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            // wireframe `.btn.google`: 12pt gap, outline border, on-surface text; 56pt / 16pt in a footer.
            HStack(spacing: Spacing.md) {
                if isLoading {
                    ProgressView()
                } else {
                    // TODO(setup): replace with the official Google "G" asset from the GoogleSignIn SDK.
                    Text(verbatim: "G").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.blue)
                }
                Text(title).typeStyle(size.type)
            }
            .frame(maxWidth: .infinity, minHeight: size.height)
            .padding(.horizontal, Spacing.xl)
        }
        .buttonStyle(PillButtonStyle(background: AppColor.googleButton, foreground: AppColor.onGoogleButton, stroke: AppColor.googleButtonStroke))
        .disabled(isLoading)
    }
}

/// "Đăng xuất" at the end of Settings (DESIGN "button-signout"): white pill, error text, error 35 % ring, card shadow.
public struct SignOutButton: View {
    private let title: String
    private let action: () -> Void

    public init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) { ButtonLabel(title: title, icon: Icon.logout, isLoading: false) }
            .buttonStyle(PillButtonStyle(
                background: AppColor.card, foreground: AppColor.error, stroke: AppColor.error.opacity(Tokens.Component.SignOut.ringMix)
            ))
            .panelShadow(cornerRadius: ComponentSize.buttonMedium / 2)
    }
}

/// 48pt round icon button of top app bars and rows (DESIGN "icon-button"); `isLeading` uses on-surface.
public struct IconButton: View {
    private let icon: String
    private let accessibilityLabel: String
    private let isLeading: Bool
    private let action: () -> Void

    public init(_ icon: String, accessibilityLabel: String, isLeading: Bool = false, action: @escaping () -> Void) {
        self.icon = icon
        self.accessibilityLabel = accessibilityLabel
        self.isLeading = isLeading
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: ComponentSize.iconSmall, weight: .regular))
                .frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
                .contentShape(Circle())
        }
        .buttonStyle(PressOpacityStyle(foreground: isLeading ? AppColor.onSurface : AppColor.onSurfaceVariant))
        .accessibilityLabel(accessibilityLabel)
    }
}

struct ButtonLabel: View {
    let title: String
    let icon: String?
    let isLoading: Bool
    @Environment(\.buttonSize) private var size

    var body: some View {
        HStack(spacing: Spacing.sm) {
            if isLoading {
                ProgressView()
            } else if let icon {
                Image(systemName: icon).font(.system(size: size == .medium ? ComponentSize.icon : ComponentSize.iconButtonLabel))
            }
            Text(title).typeStyle(size.type).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: size.height)
        .padding(.horizontal, Spacing.xl)
    }
}

/// Pill container shared by every filled / tonal / outlined button. Disabled: on-surface 10 % / 38 %.
struct PillButtonStyle: ButtonStyle {
    let background: Color
    let foreground: Color
    var stroke: Color?
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let hasContainer = stroke == nil
        return configuration.label
            .foregroundStyle(isEnabled ? foreground : AppColor.disabledContent)
            .tint(isEnabled ? foreground : AppColor.disabledContent)
            .background(isEnabled ? background : (hasContainer ? AppColor.disabledContainer : .clear), in: Capsule())
            .overlay {
                if let stroke { Capsule().strokeBorder(isEnabled ? stroke : AppColor.disabledContainer, lineWidth: 1) }
            }
            .overlay { if configuration.isPressed { Capsule().fill(foreground.opacity(0.10)) } }
            .contentShape(Capsule())
    }
}

/// No container; pressed state dims the content (text and icon buttons).
struct PressOpacityStyle: ButtonStyle {
    let foreground: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? foreground : AppColor.disabledContent)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

#Preview("Buttons") {
    VStack(spacing: Spacing.md) {
        PrimaryButton("Tạo chuyến đi", icon: Icon.add) {}
        PrimaryButton("Đang lưu", isLoading: true) {}
        PrimaryButton("Xoá", isDestructive: true) {}
        SecondaryButton("Xuất CSV", icon: Icon.spreadsheet) {}
        GhostButton("Để sau") {}
        HStack { SmallButton("Duyệt", kind: .primary) {}; SmallButton("Từ chối") {}; SmallButton("Sửa", kind: .secondary) {} }
        HStack { TextButton("Sửa", icon: Icon.edit) {}; IconButton(Icon.more, accessibilityLabel: "Thêm") {} }
        GoogleButton("Tiếp tục với Google") {}
        SignOutButton("Đăng xuất") {}
        PrimaryButton("Disabled") {}.disabled(true)
        StickyFooter { PrimaryButton("Lưu") {} }
    }
    .padding()
    .background(AppColor.contentTray)
}
