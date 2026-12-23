import LoomGeometry
import XCTest
@testable import LoomUI

final class BackdropBatchTests: XCTestCase {
    private func shared(_ areas: [[Int]], stale: Set<Int>, below: [Int: [Int]] = [:]) -> [Int]? {
        LoomBackdropBatch.sharedArea(count: areas.count, stale: stale.contains, below: { below[$0] ?? [] }) { areas[$0] }
    }

    func testClipsBecomePixelEdgesOnlyOnTheGrid() {
        XCTAssertEqual(LoomBackdropBatch.pixels(CGRect(x: 1.5, y: -2, width: 10, height: 4), scale: 2), [3, -4, 23, 4])
        XCTAssertEqual(LoomBackdropBatch.pixels(CGRect(x: 0.0004, y: 0, width: 10, height: 4), scale: 2), [0, 0, 20, 8])
        XCTAssertNil(LoomBackdropBatch.pixels(CGRect(x: 0.25, y: 0, width: 10, height: 4), scale: 2))
        XCTAssertNil(LoomBackdropBatch.pixels(CGRect(x: 0, y: 0, width: 500_000, height: 4), scale: 2))
        XCTAssertEqual(LoomBackdropBatch.pixels(.null, scale: 2), [0, 0, 0, 0])
        XCTAssertNil(LoomBackdropBatch.pixels(.infinite, scale: 2))
    }

    func testEdgesAndFramesFollowTheOriginAndScale() {
        XCTAssertEqual(LoomBackdropBatch.edges([10, 20, 30, 50], from: [4, 25]), [6, -5, 26, 25])
        XCTAssertEqual(LoomBackdropBatch.frame([3, -4, 20, 8], scale: 2), CGRect(x: 1.5, y: -2, width: 10, height: 4))
    }

    func testNeighbouringStaleBackdropsShareOneCapture() {
        let areas = [[10, 10, 100, 40], [110, 10, 100, 40], [500, 500, 10, 10]]
        XCTAssertEqual(shared(areas, stale: [0, 1]), [10, 10, 200, 40])
        XCTAssertNil(shared(areas, stale: [0]))
        XCTAssertNil(shared(areas, stale: []))
        XCTAssertNil(shared(areas, stale: [0, 1, 2]))
    }

    func testAStaleBackdropAlsoRenewsTheOnesAboveIt() {
        let areas = [[0, 0, 100, 40], [50, 0, 100, 40], [100, 0, 100, 40]]
        XCTAssertEqual(shared(areas, stale: [0], below: [1: [0]]), [0, 0, 150, 40])
        XCTAssertEqual(shared(areas, stale: [0], below: [1: [0], 2: [1]]), [0, 0, 200, 40])
        XCTAssertNil(shared(areas, stale: [2], below: [1: [0], 2: [1]]))
    }

    func testAWastefulOrOversizedCaptureIsNotShared() {
        XCTAssertEqual(shared([[0, 0, 10, 10], [20, 0, 10, 10]], stale: [0, 1]), [0, 0, 30, 10])
        XCTAssertNil(shared([[0, 0, 10, 10], [21, 0, 10, 10]], stale: [0, 1]))
        XCTAssertEqual(shared([[0, 0, 4096, 10], [4096, 0, 4096, 10]], stale: [0, 1]), [0, 0, 8192, 10])
        XCTAssertNil(shared([[0, 0, 4096, 10], [4096, 0, 4097, 10]], stale: [0, 1]))
    }
}
