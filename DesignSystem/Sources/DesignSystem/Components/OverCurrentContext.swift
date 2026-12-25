import SwiftUI
import UIKit

extension View {
    /// Presents `content` over the current context (navigation and tab bars included) on a transparent background,
    /// without the cover's slide; the content fades in. Used by dialogs and the ⋯ menu.
    /// `scales: false` keeps the content in place while it fades (FAB menu, anchored to the FAB).
    /// `onDismiss` runs once the cover is gone.
    func overCurrentContext<Overlay: View>(
        isPresented: Binding<Bool>, scales: Bool = true, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Overlay
    ) -> some View {
        overCurrentContext(isPresented: isPresented, scales: scales, onDismiss: onDismiss, backdrop: { EmptyView() }, content: content)
    }

    /// Same, with a `backdrop` (dialog scrim) drawn behind the content without any animation: it is there as soon as
    /// the cover is, and goes with it; only `content` fades / scales.
    func overCurrentContext<Backdrop: View, Overlay: View>(
        isPresented: Binding<Bool>, scales: Bool = true, onDismiss: (() -> Void)? = nil,
        @ViewBuilder backdrop: @escaping () -> Backdrop, @ViewBuilder content: @escaping () -> Overlay
    ) -> some View {
        modifier(OverCurrentContext(isPresented: isPresented, scales: scales, onDismiss: onDismiss, backdrop: backdrop, overlay: content))
    }
}

private struct OverCurrentContext<Backdrop: View, Overlay: View>: ViewModifier {
    @Binding var isPresented: Bool
    let scales: Bool
    let onDismiss: (() -> Void)?
    let backdrop: () -> Backdrop
    let overlay: () -> Overlay
    @State private var isCoverShown = false
    /// Closing: the content fades out (short3) before the cover goes away without its slide.
    @State private var isClosing = false

    func body(content: Content) -> some View {
        content
            .onAppear { isCoverShown = isPresented }
            .onChange(of: isPresented) { value in
                if value {
                    isClosing = false
                    withoutAnimation { isCoverShown = true }
                } else if isCoverShown {
                    isClosing = true
                }
            }
            .fullScreenCover(isPresented: Binding(get: { isCoverShown }, set: { value in
                isCoverShown = value
                if !value { isPresented = false }
            }), onDismiss: onDismiss) {
                ZStack {
                    backdrop()
                    FadeIn(scales: scales, isClosing: isClosing, onClosed: {
                        withoutAnimation { isCoverShown = false }
                        isClosing = false
                    }, content: overlay)
                }
                .transparentPresentation()
            }
    }

    private func withoutAnimation(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }
}

/// Dialog motion (DESIGN "Chuyển động"): in = fade + scale 0.9 → 1, medium2 emphasized decelerate; out = fade short3
/// standard accelerate. Reduce Motion: fades only (short3).
private struct FadeIn<Content: View>: View {
    let scales: Bool
    let isClosing: Bool
    let onClosed: () -> Void
    let content: () -> Content
    @State private var isVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content()
            .opacity(isVisible ? 1 : 0)
            .scaleEffect(isVisible || reduceMotion || !scales ? 1 : 0.9)
            .onAppear { withAnimation(Motion.enter(reduceMotion: reduceMotion)) { isVisible = true } }
            .task(id: isClosing) {
                guard isClosing else { return }
                withAnimation(Motion.exit(reduceMotion: reduceMotion)) { isVisible = false }
                try? await Task.sleep(nanoseconds: UInt64(Motion.short3 * 1_000_000_000))
                onClosed()
            }
    }
}

extension View {
    /// Clear background of a full-screen cover (`presentationBackground` from iOS 16.4; superview fix before).
    fileprivate func transparentPresentation() -> some View {
        Group {
            if #available(iOS 16.4, *) {
                presentationBackground(.clear)
            } else {
                background(ClearPresentationBackground())
            }
        }
    }
}

/// iOS 16.0–16.3: clears the hosting views behind a full-screen cover once it is in the window.
private struct ClearPresentationBackground: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { ClearingView() }
    func updateUIView(_ uiView: UIView, context: Context) {}

    private final class ClearingView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            superview?.superview?.backgroundColor = .clear
        }
    }
}
