import SwiftUI
import UIKit

/// One-off message at the bottom: the TripBunch snackbar (DESIGN "Thanh thông báo TripBunch", 09-errors.html) — E3
/// error with "Thử lại", E4 rule refusal with its way out, success with "Hoàn tác", or info such as `sync_taken_latest`.
public struct SnackbarMessage: Identifiable, Equatable {
    /// Picks the icon chip colours, the default glyph and the auto-hide time.
    public enum Kind: Sendable {
        /// Info / E2 (control disabled offline): white 14 % chip, action-blue glyph.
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
    /// The bar on screen: `message`, except while an info waits behind an open E4 bar (`queued`).
    @State private var shown: SnackbarMessage?
    @State private var queued: SnackbarMessage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.rootBarHidden) private var barHidden
    @Environment(\.isSnackbarVisible) private var outerSnackbarVisible
    @Environment(\.snackbarClearance) private var outerClearance
    @State private var barHeight: CGFloat = 0

    func body(content: Content) -> some View {
        // FABs sit 16pt above the bar while it is up (wireframe `.screen:has(> .snack) > .fab`).
        let clearance = shown == nil ? 0 : barHeight + Spacing.md
        content
        // The extended FAB under it collapses to its icon while a bar is up (an outer screen's bar counts too).
        .environment(\.isSnackbarVisible, outerSnackbarVisible || shown != nil)
        .environment(\.snackbarClearance, max(outerClearance, clearance))
        .overlay(alignment: .bottom) {
            if let shown {
                // Never auto-hides while VoiceOver is on.
                let timeout = voiceOver ? nil : shown.timeout
                SnackbarView(message: shown, timeout: timeout, dismiss: close)
                    .id(shown.id)  // a new message replaces the bar (and restarts its timer)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, Spacing.lg)
                    // Root screens: follows the navigation bar like the FAB (bar top + 16; bar hidden: inset + 16).
                    .offset(y: barHidden && !reduceMotion ? RootNavigationBar.clearance : 0)
                    // In: slide up + fade, medium2 emphasized decelerate; out: fade short3 standard accelerate.
                    .transition(.asymmetric(
                        insertion: reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity),
                        removal: .opacity.animation(Motion.exit(reduceMotion: reduceMotion))
                    ))
                    .task(id: shown.id) {
                        Self.announce(shown)
                        guard let timeout else { return }
                        try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                        if self.shown?.id == shown.id { close() }
                    }
            }
        }
        .animation(Motion.enter(reduceMotion: reduceMotion), value: shown)
        // FABs outside this view (the trip chat button over a tab) read it upwards.
        .preference(key: SnackbarClearanceKey.self, value: clearance)
        .onAppear { shown = message }
        .onChange(of: message) { receive($0) }
    }

    /// One bar at a time, a new one replaces the old — but an info never cuts into an open E4 bar: it waits for it
    /// to close (09-errors "Mỗi lần một thanh").
    private func receive(_ new: SnackbarMessage?) {
        guard new?.id != shown?.id else { return }
        if let new, new.kind == .info, shown?.kind == .rule {
            queued = new
        } else {
            queued = nil
            shown = new
        }
    }

    private func close() {
        shown = queued
        queued = nil
        message = shown
    }

    /// E3 / E4 interrupt speech (assertive); info / success wait for it (polite) — 09-errors "Trợ năng".
    private static func announce(_ message: SnackbarMessage) {
        let spoken = [message.title, message.text].compactMap { $0 }.joined(separator: ". ")
        let polite = message.kind == .info || message.kind == .success
        UIAccessibility.post(
            notification: .announcement,
            argument: NSAttributedString(string: spoken, attributes: [.accessibilitySpeechQueueAnnouncement: polite])
        )
    }
}

/// Ink-blue bar (`color.snackbar`), radius 16, 32pt kind chip, aqua action pill, optional ✕, 3pt timer bar at the bottom.
/// One line: [chip] [text] [action] [✕]. With a title: [chip] [title + body] [✕], action right-aligned below.
/// Swipe sideways to dismiss (09-errors); VoiceOver: the escape gesture.
struct SnackbarView: View {
    let message: SnackbarMessage
    let timeout: Double?
    let dismiss: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var remaining: CGFloat = 1
    @State private var dragX: CGFloat = 0

    var body: some View {
        Group {
            if message.title == nil { oneLine } else { twoLine }
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .foregroundStyle(AppColor.snackbarContent)
        .background(AppColor.snackbarBackground)
        .overlay(alignment: .bottomLeading) { timerBar }
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        // Dark: 1pt white 6 % inner rim.
        .overlay(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(
            AppColor.dynamic(0xFFFFFF, 0xFFFFFF, lightAlpha: 0, darkAlpha: Tokens.Component.Snackbar.darkRimAlpha), lineWidth: 1
        ))
        .snackbarShadow()
        .offset(x: dragX)
        .opacity(1 - min(abs(dragX) / 300, 0.5))
        .gesture(swipeToDismiss)
        .accessibilityAction(.escape, dismiss)
    }

    private var swipeToDismiss: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                if abs(value.translation.width) > abs(value.translation.height) { dragX = value.translation.width }
            }
            .onEnded { value in
                if abs(value.predictedEndTranslation.width) > 120 {
                    dismiss()
                } else {
                    withAnimation(Motion.standard(reduceMotion: reduceMotion)) { dragX = 0 }
                }
            }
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

extension EnvironmentValues {
    /// True while a snackbar is shown over this view: `ExtendedFab` collapses to its 56pt icon.
    var isSnackbarVisible: Bool {
        get { self[SnackbarVisibleKey.self] }
        set { self[SnackbarVisibleKey.self] = newValue }
    }
}

private struct SnackbarVisibleKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// How far a FAB under a snackbar rises so the bar stays visible (bar height + 16; 0 = no bar).
    public var snackbarClearance: CGFloat {
        get { self[SnackbarClearanceEnvKey.self] }
        set { self[SnackbarClearanceEnvKey.self] = newValue }
    }
}

private struct SnackbarClearanceEnvKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

/// `snackbarClearance` of a bar inside a subtree, for a FAB laid over that subtree from outside it.
public struct SnackbarClearanceKey: PreferenceKey {
    public static let defaultValue: CGFloat = 0
    public static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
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
