import SwiftUI
import UIKit

/// One-off message at the bottom (E3 error with "Thử lại", or info such as `sync_taken_latest`).
public struct SnackbarMessage: Identifiable, Equatable {
    public enum Style: Sendable { case info, error }

    public let id = UUID()
    public let text: String
    public let style: Style
    public let actionTitle: String?
    public let action: (@MainActor () -> Void)?

    public init(_ text: String, style: Style = .info, actionTitle: String? = nil, action: (@MainActor () -> Void)? = nil) {
        self.text = text
        self.style = style
        self.actionTitle = actionTitle
        self.action = action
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
                SnackbarView(message: message) { self.message = nil }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.bottom, Spacing.lg)
                    // Root screens: follows the navigation bar like the FAB (bar top + 16; bar hidden: inset + 16).
                    .offset(y: barHidden && !reduceMotion ? RootNavigationBar.clearance : 0)
                    // In: slide up + fade, medium2 emphasized decelerate; out: fade short3 standard accelerate.
                    .transition(.asymmetric(
                        insertion: reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity),
                        removal: .opacity.animation(Motion.exit(reduceMotion: reduceMotion))
                    ))
                    .task(id: message.id) {
                        UIAccessibility.post(notification: .announcement, argument: message.text)
                        // `motion.snackbarTimeout`: 4 s, 10 s with an action; never while VoiceOver is on.
                        guard !voiceOver else { return }
                        let timeout = message.action == nil
                            ? Tokens.Motion.SnackbarTimeout.default : Tokens.Motion.SnackbarTimeout.withAction
                        try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                        if self.message?.id == message.id { self.message = nil }
                    }
            }
        }
        .animation(Motion.enter(reduceMotion: reduceMotion), value: message)
    }
}

private struct SnackbarView: View {
    let message: SnackbarMessage
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            // Error icon `inverseError` (light #FFB4AB, dark #BA1A1A on the light inverse surface); info inverse-primary.
            Image(systemName: message.style == .error ? Icon.alert : Icon.sync).font(.system(size: ComponentSize.iconSmall))
                .foregroundStyle(message.style == .error ? AppColor.snackbarAlert : AppColor.inversePrimary)
            Text(message.text).typeStyle(.bodyMedium).frame(maxWidth: .infinity, alignment: .leading)
            if let title = message.actionTitle, let action = message.action {
                Button(title) {
                    dismiss()
                    action()
                }
                .typeStyle(.labelLarge)
                .foregroundStyle(AppColor.inversePrimary)
                .frame(minHeight: TouchTarget.minimum)
            }
        }
        .padding(.leading, Spacing.lg)
        .padding(.trailing, Spacing.sm)
        .frame(minHeight: 48)
        .foregroundStyle(AppColor.inverseOnSurface)
        .background(AppColor.inverseSurface, in: RoundedRectangle(cornerRadius: Radius.extraSmall))
        .elevation(.level3)
    }
}

extension View {
    /// Shows `message` until it times out, its action is tapped, or it is replaced.
    public func snackbar(_ message: Binding<SnackbarMessage?>) -> some View {
        modifier(SnackbarModifier(message: message))
    }
}

#Preview("Snackbar") {
    Color.clear.snackbar(.constant(SnackbarMessage(
        "Chưa duyệt được Thảo. Kiểm tra mạng rồi thử lại.", style: .error, actionTitle: "Thử lại", action: {}
    )))
}
