@testable import TripBunch
import XCTest

/// App-target smoke test; module logic is tested under Packages/Tests.
final class TripBunchTests: XCTestCase {
    @MainActor
    func testCameraFlowsArePresentedFullScreen() {
        XCTAssertEqual(AppRoute.members(.scan).presentation, .cover)
        XCTAssertEqual(AppRoute.trips(.list).presentation, .sheet)
    }
}
