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

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                SnackbarView(message: message) { self.message = nil }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.bottom, Spacing.lg)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .task(id: message.id) {
                        UIAccessibility.post(notification: .announcement, argument: message.text)
                        // E3 snackbars hide after 8 s (09-errors).
                        try? await Task.sleep(nanoseconds: 8_000_000_000)
                        if self.message?.id == message.id { self.message = nil }
                    }
            }
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: message)
    }
}

private struct SnackbarView: View {
    let message: SnackbarMessage
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: message.style == .error ? Icon.alert : Icon.sync)
            Text(message.text).typeStyle(.caption).frame(maxWidth: .infinity, alignment: .leading)
            if let title = message.actionTitle, let action = message.action {
                Button(title) {
                    dismiss()
                    action()
                }
                .typeStyle(.label)
                .foregroundStyle(AppColor.primaryContainer)
                .frame(minHeight: TouchTarget.minimum)
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .foregroundStyle(Color.white)
        .background(AppColor.onSurface, in: RoundedRectangle(cornerRadius: Radius.md))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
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
