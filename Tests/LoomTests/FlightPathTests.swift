import LoomGeometry
import XCTest

final class FlightPathTests: XCTestCase {
    func testAFlightStartsAndLandsAtItsEnds() {
        let start = CGPoint(x: 30, y: 270), end = CGPoint(x: 220, y: 60), path = LoomFlightPath.points(from: start, to: end, elevation: 50)
        XCTAssertEqual(LoomFlightPath.point(on: path, at: 0), start)
        XCTAssertEqual(LoomFlightPath.point(on: path, at: 1), end)
        XCTAssertGreaterThan(path[4].y, start.y)
        XCTAssertEqual([0, 0.5, 1].map { LoomFlightPath.scale(at: $0, peak: 2) }, [1, 2, 1])
    }
}
