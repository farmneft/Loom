import XCTest
import LoomCoreAnimation
@testable import LoomNavigation

final class NavigationLayoutTests: XCTestCase {
    func testLayoutTokensDriveBothSwipeAndTransitionAndRestoreDefaults() {
        defer { LoomNavigationStage.installLayoutTokens([:]) }
        LoomNavigationStage.installLayoutTokens(["navigationDepth": 4, "modalShadowRadius": 8])
        XCTAssertEqual(NavigationLayout.depth, 4)
        XCTAssertEqual(LoomModalTransition.shadowRadius, 8)
        LoomNavigationStage.installLayoutTokens([:])
        XCTAssertEqual(NavigationLayout.depth, 3)
        XCTAssertEqual(LoomModalTransition.shadowRadius, 20)
    }
}
