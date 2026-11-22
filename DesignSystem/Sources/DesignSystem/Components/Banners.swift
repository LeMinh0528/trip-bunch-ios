import SwiftUI

/// Full-width message bar (info: teal mist; warning: amber; danger: red-soft) with optional action text.
public struct Banner: View {
    public enum Style: Sendable { case info, warning, danger }

    private let text: String
    private let style: Style
    private let actionTitle: String?
    private let action: (() -> Void)?

    public init(_ text: String, style: Style = .info, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.text = text
        self.style = style
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        Button { action?() } label: {
            HStack(alignment: .top, spacing: Spacing.sm) {
                Image(systemName: style == .info ? Icon.info : Icon.warning)
                Text(text).typeStyle(.caption).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                if let actionTitle {
                    Text(actionTitle).typeStyle(.label)
                } else if action != nil {
                    Image(systemName: Icon.chevronRight).imageScale(.small)
                }
            }
            .padding(Spacing.md)
            .foregroundStyle(colors.foreground)
            .background(colors.background, in: RoundedRectangle(cornerRadius: Radius.md))
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .accessibilityElement(children: .combine)
    }

    private var colors: (background: Color, foreground: Color) {
        switch style {
        case .info: (AppColor.primaryContainer, AppColor.onPrimaryContainer)
        case .warning: (AppColor.warningContainer, AppColor.onWarningContainer)
        case .danger: (AppColor.negativeContainer, AppColor.negative)
        }
    }
}

/// Permanent guest banner (FR-USER-12); tap → upgrade (SCR-002).
public struct GuestBanner: View {
    private let action: () -> Void
    public init(action: @escaping () -> Void) { self.action = action }
    public var body: some View { Banner(tr("trl_guest_banner"), style: .info, action: action) }
}

/// Highlighted card at the top of a trip tab: end-trip prompt, archived/read-only notice, settling progress.
public struct PromptCard<Accessory: View>: View {
    private let icon: String
    private let title: String
    private let message: String?
    private let accessory: Accessory

    public init(icon: String, title: String, message: String? = nil, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.icon = icon
        self.title = title
        self.message = message
        self.accessory = accessory()
    }

    public var body: some View {
        Card(style: .highlight) {
            HStack(alignment: .top, spacing: Spacing.md) {
                IconTile(icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).typeStyle(.bodyStrong).foregroundStyle(AppColor.onSurface)
                    if let message { Text(message).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
                }
                Spacer(minLength: 0)
            }
            accessory
        }
    }
}

#Preview("Banners") {
    VStack(spacing: Spacing.md) {
        GuestBanner {}
        Banner("1 khoản chi chưa gửi được nên trip này tạm dừng đồng bộ", style: .danger, actionTitle: "Xử lý") {}
        Banner("Trip này đã đủ 2.000 khoản chi.", style: .warning)
        PromptCard(icon: Icon.flag, title: "Chuyến đi đã qua ngày kết thúc", message: "Kết thúc hành trình để tính tiền?") {
            HStack { PrimaryButton("Kết thúc hành trình") {}; GhostButton("Để sau") {} }
        }
        PromptCard(icon: Icon.archive, title: "Trip đã lưu trữ, chỉ xem")
    }
    .padding()
    .background(AppColor.background)
}
