import AppComposition
import SwiftUI
import UIKit

@main
struct TripBunchApp: App {
    @StateObject private var app: AppModel
    private let navigator: AppNavigator

    init() {
        let container = AppContainer(environment: .fromInfoPlist())
        let model = AppModel(container: container)
        _app = StateObject(wrappedValue: model)
        navigator = AppNavigator(container: container, app: model)
        CrashReporting.start()
        BackgroundSync.register(container)
        TapOutsideEndsEditing.install()
    }

    var body: some Scene {
        WindowGroup {
            RootView(app: app, navigator: navigator)
        }
    }
}

/// Tapping anywhere outside a text field ends editing (focus + keyboard), app-wide. One tap recognizer per key
/// window; sheets and covers are presented in the same window. It never cancels or delays other touches.
private final class TapOutsideEndsEditing: NSObject, UIGestureRecognizerDelegate {
    private static let shared = TapOutsideEndsEditing()

    static func install() {
        // `queue: .main` runs the block on the main thread; assumeIsolated tells the compiler so.
        NotificationCenter.default.addObserver(forName: UIWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
            let window = note.object as? UIWindow
            MainActor.assumeIsolated {
                guard let window, window.gestureRecognizers?.contains(where: { $0.delegate === shared }) != true else { return }
                let tap = UITapGestureRecognizer(target: shared, action: #selector(endEditing))
                tap.cancelsTouchesInView = false
                tap.delaysTouchesEnded = false
                tap.delegate = shared
                window.addGestureRecognizer(tap)
            }
        }
    }

    @objc private func endEditing(_ tap: UITapGestureRecognizer) {
        tap.view?.endEditing(true)
    }

    /// A tap on a field (or inside one) focuses that field instead.
    func gestureRecognizer(_: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var view = touch.view
        while let current = view {
            if current is UITextField || current is UITextView { return false }
            view = current.superview
        }
        return true
    }

    func gestureRecognizer(_: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer) -> Bool {
        true
    }
}
