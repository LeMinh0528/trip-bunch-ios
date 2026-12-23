import SwiftUI

/// Full-width message (DESIGN "banner"): 12pt corners, 12/16 padding, Body Medium. Info secondary-container,
/// warning warning-container, danger error-container (E5 sync banner). Optional action text.
public struct Banner: View {
    public enum Style: Sendable { case info, warning, danger }

    private let text: String
    private let style: Style
    private let icon: String?
    private let actionTitle: String?
    private let action: (() -> Void)?

    /// `icon` overrides the style's default (info / warning triangle).
    public init(_ text: String, style: Style = .info, icon: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.text = text
        self.style = style
        self.icon = icon
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        Button { action?() } label: {
            // wireframe `.banner`: icon aligned to the first line.
            HStack(alignment: .top, spacing: Spacing.md) {
                Image(systemName: icon ?? (style == .info ? Icon.info : Icon.warning)).font(.system(size: ComponentSize.iconSmall))
                    .frame(height: 20)
                Text(text).typeStyle(.bodyMedium).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                if let actionTitle {
                    Text(actionTitle).typeStyle(.labelLarge)
                } else if action != nil {
                    Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconChip))
                }
            }
            .padding(.vertical, Spacing.md)
            .padding(.horizontal, Spacing.lg)
            .foregroundStyle(colors.foreground)
            .background(colors.background, in: RoundedRectangle(cornerRadius: Radius.md))
        }
        .buttonStyle(.plain)
        .allowsHitTesting(action != nil)  // not `.disabled`: it greys out an informational banner
        .accessibilityElement(children: .combine)
    }

    private var colors: (background: Color, foreground: Color) {
        switch style {
        case .info: (AppColor.secondaryContainer, AppColor.onSecondaryContainer)
        case .warning: (AppColor.warningContainer, AppColor.onWarningContainer)
        case .danger: (AppColor.errorContainer, AppColor.onErrorContainer)
        }
    }
}

/// Permanent guest banner (FR-USER-12, FR-USER-15, `component.guestBanner`): white card, 1pt outline; row = info
/// icon, "Chỉ lưu trên máy này" (600), text link "Đăng nhập" → upgrade (SCR-002, only the link is tappable); under it
/// the 90-day line, indented to the title.
public struct GuestBanner: View {
    private typealias G = Tokens.Component.GuestBanner
    private let action: () -> Void
    public init(action: @escaping () -> Void) { self.action = action }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: G.radius, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: G.gap) {
                Image(systemName: Icon.info)
                    .font(.system(size: 20))
                    .foregroundStyle(AppColor.onSurfaceVariant)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                Text(tr("trl_guest_banner"))
                    .typeFace(.labelLarge, size: 14, lineHeight: 20)
                    .foregroundStyle(AppColor.onSurface)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: action) {
                    Text(tr("trl_guest_sign_in")).typeFace(.labelLarge, size: 14, lineHeight: 20).lineLimit(1)
                        .padding(.horizontal, G.linkPaddingX)
                        .frame(minHeight: G.linkHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressOpacityStyle(foreground: AppColor.primary))
                .fixedSize()
            }
            // A guest is deleted after 90 days without opening the app (FR-USER-15).
            Text(tr("trl_guest_banner_body"))
                .typeStyle(.bodySmall)
                .foregroundStyle(AppColor.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 20 + G.gap)
                .padding(.trailing, G.linkPaddingX)
        }
        .padding(.leading, G.paddingStart)
        .padding(.trailing, G.paddingEnd)
        .padding(.top, G.paddingTop)
        .padding(.bottom, G.paddingBottom)
        .background(AppColor.guestBanner, in: shape)
        .overlay(shape.strokeBorder(AppColor.outlineVariant, lineWidth: G.border))
    }
}

/// Reminder card at the top of a trip tab (DESIGN "Thẻ nhắc": end-trip prompt, archived notice, settling): white
/// card, 40pt icon tile + text, then the accessory row — put "Để sau" first (hugging) and the main action last
/// (`PromptActions`).
public struct PromptCard<Accessory: View>: View {
    private let icon: String
    private let title: String
    private let message: String?
    private let isWarning: Bool
    private let accessory: Accessory

    public init(
        icon: String, title: String, message: String? = nil, isWarning: Bool = false,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.isWarning = isWarning
        self.accessory = accessory()
    }

    public var body: some View {
        // wireframe `.card.prompt`: icon row centred, 12pt to the buttons; no extra space without buttons.
        Card {
            HStack(alignment: .center, spacing: Spacing.md) {
                IconTile(icon, isWarning: isWarning)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)  // `.card.prompt .b` 14
                    if let message { Text(message).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
                }
                Spacer(minLength: 0)
            }
            if Accessory.self != EmptyView.self { accessory.padding(.top, Spacing.xs) }
        }
    }
}

/// Two buttons on one row of a `PromptCard`: "Để sau" (tonal, hugging) left, main action (filled, fills) right.
public struct PromptActions: View {
    private let laterTitle: String
    private let actionTitle: String
    private let onLater: () -> Void
    private let onAction: () -> Void

    public init(laterTitle: String, actionTitle: String, onLater: @escaping () -> Void, onAction: @escaping () -> Void) {
        self.laterTitle = laterTitle
        self.actionTitle = actionTitle
        self.onLater = onLater
        self.onAction = onAction
    }

    public var body: some View {
        ButtonRow {
            GhostButton(laterTitle, action: onLater)
        } primary: {
            PrimaryButton(actionTitle, action: onAction)
        }
    }
}

/// Secondary (hugging) + main (filling) buttons on one row; stacked full width, main on top, when they do not fit
/// (large text, English — DESIGN "Cỡ chữ lớn 200%").
public struct ButtonRow<Secondary: View, Primary: View>: View {
    private let secondary: Secondary
    private let primary: Primary

    public init(@ViewBuilder secondary: () -> Secondary, @ViewBuilder primary: () -> Primary) {
        self.secondary = secondary()
        self.primary = primary()
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                secondary.fixedSize(horizontal: true, vertical: false)
                primary
            }
            VStack(spacing: Spacing.sm) {
                primary
                secondary
            }
        }
    }
}

#Preview("Banners") {
    VStack(spacing: Spacing.md) {
        GuestBanner {}
        Banner("1 khoản chi chưa gửi được nên chuyến đi này tạm dừng đồng bộ", style: .danger, actionTitle: "Xử lý") {}
        Banner("Chuyến đi này đã đủ 2.000 khoản chi.", style: .warning)
        PromptCard(icon: Icon.flag, title: "Chuyến đi đã qua ngày kết thúc", message: "Kết thúc hành trình để tính tiền?") {
            PromptActions(laterTitle: "Để sau", actionTitle: "Kết thúc hành trình", onLater: {}, onAction: {})
        }
        PromptCard(icon: Icon.archive, title: "Chuyến đi đã lưu trữ, chỉ xem")
    }
    .padding()
    .background(AppColor.contentTray)
}
