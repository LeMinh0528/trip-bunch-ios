import UIKit

/// Band screens hide the navigation bar (they draw their own teal header); UIKit then disables the
/// interactive pop gesture. Re-enable it whenever there is something to pop (CODING_RULES §7.2 symmetric back).
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
