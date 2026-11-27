import AppComposition
@testable import TripBunch
import TripDomain
import XCTest

/// App-target smoke test; module logic is tested under Packages/Tests.
final class TripBunchTests: XCTestCase {
    @MainActor
    func testCameraFlowsArePresentedFullScreen() {
        XCTAssertEqual(AppRoute.members(.scan).presentation, .cover)
        XCTAssertEqual(AppRoute.trips(.list).presentation, .sheet)
    }

    /// The test host is the Debug (prod) build: its Info.plist carries the prod values, and invite links are only
    /// recognised for the environment's own web host.
    func testEnvironmentComesFromInfoPlistAndScopesInviteLinks() throws {
        let environment = AppEnvironment.fromInfoPlist()
        XCTAssertEqual(environment.name, .prod)
        XCTAssertEqual(environment.webBaseURL.absoluteString, "https://tripbunchapp.com")

        let token = "k3P9xQ2mZ7vT1bW4nR8yLq"
        let prod = InviteLinkParser(webBaseURL: environment.webBaseURL)
        let alpha = InviteLinkParser(webBaseURL: try XCTUnwrap(URL(string: "https://alpha.tripbunchapp.com")))
        XCTAssertEqual(prod.token(in: "Vào trip nhé: https://tripbunchapp.com/i/\(token)"), token)
        XCTAssertEqual(prod.token(in: "www.tripbunchapp.com/i/\(token)"), token)
        XCTAssertNil(prod.token(in: "https://alpha.tripbunchapp.com/i/\(token)"))
        XCTAssertEqual(alpha.token(in: "alpha.tripbunchapp.com/i/\(token)"), token)
        XCTAssertNil(alpha.token(in: "https://tripbunchapp.com/i/\(token)"))
    }
}
