import LoomCore
import XCTest

final class ShimmerSweepTests: XCTestCase {
    private func sweep(_ options: [String: Value]) -> LoomShimmerSweep {
        LoomShimmerSweep(LoomRecord(options), in: CGSize(width: 200, height: 40))
    }

    func testTheBandCrossesTheViewOnceInEveryPeriod() {
        let sweep = sweep(["band": .double(80), "duration": .double(1)])
        XCTAssertEqual(sweep.frame(at: 0), CGRect(x: -80, y: 0, width: 80, height: 40))
        XCTAssertEqual(sweep.frame(at: 3), sweep.frame)
        XCTAssertEqual(sweep.frame(at: 3.5).minX, -80 + 280 * 0.6847, accuracy: 0.05)
        XCTAssertEqual(sweep.frame(at: 3.9999999).minX, 200, accuracy: 0.05)
        XCTAssertEqual(sweep.rest(at: 3.5), 0)
    }

    func testAVerticalBandHasItsOwnSizeAndMovesDown() {
        let sweep = sweep(["vertical": .bool(true)])
        XCTAssertEqual(sweep.frame, CGRect(x: 0, y: -250, width: 200, height: 250))
        XCTAssertEqual(sweep.motion.travel, 290)
        XCTAssertEqual(sweep.frame(at: 0.75).minX, 0)
        XCTAssertGreaterThan(sweep.frame(at: 0.75).minY, -250)
    }

    func testAStaticSweepRestsUntilTheNextPeriod() {
        let sweep = sweep(["static": .bool(true)])
        XCTAssertEqual(sweep.duration, 0.7)
        XCTAssertNotEqual(sweep.frame(at: 2.5), sweep.frame)
        XCTAssertEqual(sweep.frame(at: 3), sweep.frame)
        XCTAssertEqual(sweep.rest(at: 3), 1, accuracy: 1e-9)
    }

    func testPartsOfOneAreaShareTheSweep() {
        let within: [String: Value] = ["within": .list([.double(400), .double(90)]), "at": .list([.double(150), .double(20)])]
        let part = sweep(within), whole = LoomShimmerSweep(LoomRecord([:]), in: CGSize(width: 400, height: 90))
        XCTAssertEqual(part.motion.travel, whole.motion.travel)
        XCTAssertEqual(part.frame(at: 0.4), whole.frame(at: 0.4).offsetBy(dx: -150, dy: -20))
    }
}
