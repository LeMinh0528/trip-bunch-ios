import SwiftUI
import UIKit

/// One-off message at the bottom: the TripBunch snackbar (DESIGN "Thanh thông báo TripBunch", 09-errors.html) — E3
/// error with "Thử lại", E4 rule refusal with its way out, success with "Hoàn tác", or info such as `sync_taken_latest`.
public struct SnackbarMessage: Identifiable, Equatable {
    /// Picks the icon chip colours, the default glyph and the auto-hide time.
    public enum Kind: Sendable {
        /// Info / E2 (control disabled offline): white 14 % chip, aqua glyph.
        case info
        /// E3 network / server failure: error-container chip.
        case error
        /// E4 refused by a trip rule: warning-container chip, ✕ by default.
        case rule
        /// Done, usually with "Hoàn tác": success-container chip.
        case success
    }

    /// The first API's two styles (`.info` / `.error`), kept for the `style:` call sites.
    public typealias Style = Kind

    public let id = UUID()
    public let kind: Kind
    /// Bold first line; nil = one-line bar.
    public let title: String?
    public let text: String
    /// SF Symbol of the chip; nil = the kind's glyph.
    public let icon: String?
    public let actionTitle: String?
    public let action: (@MainActor () -> Void)?
    /// Shows the ✕ button.
    public let dismissible: Bool

    /// `dismissible` nil = ✕ only on `.rule`.
    public init(
        _ text: String, kind: Kind = .info, title: String? = nil, icon: String? = nil, actionTitle: String? = nil,
        dismissible: Bool? = nil, action: (@MainActor () -> Void)? = nil
    ) {
        self.text = text
        self.kind = kind
        self.title = title
        self.icon = icon
        self.actionTitle = actionTitle
        self.action = action
        self.dismissible = dismissible ?? (kind == .rule)
    }

    public init(_ text: String, style: Style, actionTitle: String? = nil, action: (@MainActor () -> Void)? = nil) {
        self.init(text, kind: style, actionTitle: actionTitle, action: action)
    }

    /// Auto-hide time in seconds (`motion.snackbarTimeout`); nil = stays until ✕, its action or a new message.
    /// error 10 s, info 4 s (8 s with an action), success 4 s / 8 s with "Hoàn tác", rule 10 s / never with an action.
    public var timeout: Double? {
        typealias T = Tokens.Motion.SnackbarTimeout
        let hasAction = action != nil && actionTitle != nil
        switch kind {
        case .error: return T.error
        case .rule: return hasAction ? nil : T.error
        case .info, .success: return hasAction ? T.withAction : T.default
        }
    }

    public static func == (lhs: SnackbarMessage, rhs: SnackbarMessage) -> Bool { lhs.id == rhs.id }
}

private struct SnackbarModifier: ViewModifier {
    @Binding var message: SnackbarMessage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.rootBarHidden) private var barHidden

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                // Never auto-hides while VoiceOver is on.
                let timeout = voiceOver ? nil : message.timeout
                SnackbarView(message: message, timeout: timeout) { self.message = nil }
                    .id(message.id)  // a new message replaces the bar (and restarts its timer)
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, Spacing.lg)
                    // Root screens: follows the navigation bar like the FAB (bar top + 16; bar hidden: inset + 16).
                    .offset(y: barHidden && !reduceMotion ? RootNavigationBar.clearance : 0)
                    // In: slide up + fade, medium2 emphasized decelerate; out: fade short3 standard accelerate.
                    .transition(.asymmetric(
                        insertion: reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity),
                        removal: .opacity.animation(Motion.exit(reduceMotion: reduceMotion))
                    ))
                    .task(id: message.id) {
                        let spoken = [message.title, message.text].compactMap { $0 }.joined(separator: ". ")
                        UIAccessibility.post(notification: .announcement, argument: spoken)
                        guard let timeout else { return }
                        try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                        if self.message?.id == message.id { self.message = nil }
                    }
            }
        }
        .animation(Motion.enter(reduceMotion: reduceMotion), value: message)
    }
}

/// Teal bar (`color.snackbar`), radius 16, 32pt kind chip, aqua action pill, optional ✕, 3pt timer bar at the bottom.
/// One line: [chip] [text] [action] [✕]. With a title: [chip] [title + body] [✕], action right-aligned below.
struct SnackbarView: View {
    let message: SnackbarMessage
    let timeout: Double?
    let dismiss: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var remaining: CGFloat = 1

    var body: some View {
        Group {
            if message.title == nil { oneLine } else { twoLine }
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .foregroundStyle(AppColor.snackbarContent)
        .background(AppColor.snackbarBackground)
        .overlay(alignment: .bottomLeading) { timerBar }
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        // `color.snackbar.derived.shadow`: 0 8 24 teal 32 % + 0 2 6 black 16 %.
        .shadow(color: AppColor.snackbarBackground.opacity(0.32), radius: 12, y: 8)
        .shadow(color: .black.opacity(0.16), radius: 3, y: 2)
    }

    private var oneLine: some View {
        HStack(spacing: Spacing.md) {
            chip
            Text(message.text).typeStyle(.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
            actionButton
            closeButton
        }
        .padding(.vertical, 10)
        .padding(.leading, Spacing.md)
        .padding(.trailing, 10)
    }

    private var twoLine: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(alignment: .top, spacing: Spacing.md) {
                chip.padding(.top, Spacing.xs)
                VStack(alignment: .leading, spacing: 2) {
                    Text(message.title ?? "").typeFace(.titleCard, size: 16, lineHeight: 21)
                    Text(message.text).typeStyle(.bodyMedium).opacity(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                closeButton.padding(.top, -2).padding(.trailing, -4)
            }
            actionButton
        }
        .padding(Spacing.md)
    }

    private var chip: some View {
        let (fill, glyph): (Color, Color) = switch message.kind {
        case .info: (.white.opacity(0.14), AppColor.snackbarAction)
        case .error: (AppColor.errorContainer, AppColor.onErrorContainer)
        case .rule: (AppColor.warningContainer, AppColor.onWarningContainer)
        case .success: (AppColor.successContainer, AppColor.onSuccessContainer)
        }
        return Image(systemName: message.icon ?? Self.defaultIcon(message.kind))
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(glyph)
            .frame(width: 32, height: 32)
            .background(fill, in: Circle())
            .accessibilityHidden(true)
    }

    private static func defaultIcon(_ kind: SnackbarMessage.Kind) -> String {
        switch kind {
        case .info: Icon.info
        case .error: Icon.alert
        case .rule: Icon.lock
        case .success: Icon.check
        }
    }

    @ViewBuilder private var actionButton: some View {
        if let title = message.actionTitle, let action = message.action {
            Button {
                dismiss()
                action()
            } label: {
                Text(title).typeFace(.titleCard, size: 15, lineHeight: 20).lineLimit(1)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .foregroundStyle(AppColor.onSnackbarAction)
                    .background(AppColor.snackbarAction, in: Capsule())
                    // 48pt touch target without growing the 56pt bar.
                    .contentShape(Capsule().inset(by: -6))
            }
            .buttonStyle(.plain)
            .fixedSize()
        }
    }

    @ViewBuilder private var closeButton: some View {
        if message.dismissible {
            Button(action: dismiss) {
                Image(systemName: Icon.close).font(.system(size: 20))
                    .frame(width: 32, height: 32)
                    .foregroundStyle(AppColor.snackbarContent.opacity(0.8))
                    .contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("action_close"))
        }
    }

    /// Shrinks from full width to 0 over the auto-hide time; not drawn without one or under Reduce Motion.
    @ViewBuilder private var timerBar: some View {
        if let timeout, !reduceMotion {
            GeometryReader { proxy in
                AppColor.snackbarAction.opacity(0.75)
                    .frame(width: proxy.size.width * remaining, height: 3)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .accessibilityHidden(true)
            .onAppear { withAnimation(.linear(duration: timeout)) { remaining = 0 } }
        }
    }
}

extension View {
    /// Shows `message` until it times out (`SnackbarMessage.timeout`), its action or ✕ is tapped, or it is replaced.
    /// Screens with a sticky foot button apply it to the part above the footer so the bar sits over the button.
    public func snackbar(_ message: Binding<SnackbarMessage?>) -> some View {
        modifier(SnackbarModifier(message: message))
    }
}

#Preview("Snackbar") {
    VStack(spacing: Spacing.md) {
        SnackbarView(
            message: SnackbarMessage("Chưa duyệt được Thảo. Kiểm tra mạng rồi thử lại.", style: .error, actionTitle: "Thử lại") {},
            timeout: Tokens.Motion.SnackbarTimeout.error, dismiss: {}
        )
        SnackbarView(
            message: SnackbarMessage(
                "Google chưa xác nhận được tài khoản. Thử lại sau ít phút.", kind: .error,
                title: "Đăng nhập không thành công", actionTitle: "Thử lại"
            ) {},
            timeout: Tokens.Motion.SnackbarTimeout.error, dismiss: {}
        )
        SnackbarView(
            message: SnackbarMessage(
                "Lan còn nợ 200.000đ trong chuyến đi. Ghi chuyển tiền hoặc tất toán xong rồi xoá lại.", kind: .rule,
                title: "Chưa xoá được Lan", icon: Icon.scale, actionTitle: "Xem số dư của Lan"
            ) {},
            timeout: nil, dismiss: {}
        )
        SnackbarView(message: SnackbarMessage("Đã lấy bản mới nhất"), timeout: Tokens.Motion.SnackbarTimeout.default, dismiss: {})
        SnackbarView(
            message: SnackbarMessage("Đã bỏ yêu thích", kind: .success, actionTitle: "Hoàn tác") {},
            timeout: Tokens.Motion.SnackbarTimeout.withAction, dismiss: {}
        )
    }
    .padding(Spacing.md)
    .frame(maxHeight: .infinity)
    .background(AppColor.surface)
}
