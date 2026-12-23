import XCTest
@testable import LoomUI

final class WallpaperBackgroundLayoutTests: XCTestCase {
    private func points(_ size: CGSize, _ rotation: CGFloat) -> [CGFloat] {
        let (a, b) = LoomWallpaperBackground.points(size: size, rotation: rotation)
        return [a.x, a.y, b.x, b.y]
    }

    private func assertEqual(_ a: [CGFloat], _ b: [CGFloat], line: UInt = #line) {
        XCTAssertEqual(a.count, b.count, line: line)
        for (x, y) in zip(a, b) { XCTAssertEqual(x, y, accuracy: 0.000001, line: line) }
    }

    func testLinearStopsRunFromTheFirstToTheSecondColor() {
        let stops = LoomWallpaperBackground.linearStops(from: [0, 1, 0.5, 1], to: [1, 0, 0.5, 1])
        XCTAssertEqual(stops.count, 9)
        XCTAssertEqual(stops[0].location, 0)
        XCTAssertEqual(stops[0].components, [0, 1, 0.5, 1])
        XCTAssertEqual(stops[2].location, 0.25)
        XCTAssertEqual(stops[2].components, [0.25, 0.75, 0.5, 1])
        XCTAssertEqual(stops[8].location, 1)
        XCTAssertEqual(stops[8].components, [1, 0, 0.5, 1])
    }

    func testGradientPointsFollowTheRotation() {
        let square = CGSize(width: 100, height: 100)
        assertEqual(points(square, 0), [0.5, 1, 0.5, 0])
        assertEqual(points(square, 90), [0, 0.5, 1, 0.5])
        assertEqual(points(square, 180), [0.5, 0, 0.5, 1])
        assertEqual(points(CGSize(width: 200, height: 100), 90), [0.25, 0.5, 0.75, 0.5])
    }

    func testUntiledPatternFillsAtLeastFiveHundredPoints() {
        let bounds = CGSize(width: 300, height: 200), image = CGSize(width: 100, height: 100)
        XCTAssertEqual(LoomWallpaperBackground.tileRects(bounds: bounds, image: image, tiled: false, fromBottom: false), [CGRect(x: -100, y: 0, width: 500, height: 500)])
        XCTAssertEqual(LoomWallpaperBackground.tileRects(bounds: bounds, image: image, tiled: false, fromBottom: true), [CGRect(x: -100, y: -300, width: 500, height: 500)])
    }

    func testTiledPatternRepeatsAcrossTheWidth() {
        let bounds = CGSize(width: 700, height: 600)
        let tiles = LoomWallpaperBackground.tileRects(bounds: bounds, image: CGSize(width: 100, height: 200), tiled: true, fromBottom: false)
        XCTAssertEqual(tiles, [0, 300, 600].map { CGRect(x: $0, y: 0, width: 300, height: 600) })
        let wide = LoomWallpaperBackground.tileRects(bounds: bounds, image: CGSize(width: 700, height: 100), tiled: true, fromBottom: false)
        XCTAssertEqual(wide, [CGRect(x: -1750, y: 0, width: 4200, height: 600)])
    }

    func testTilesStopAtTheirLimitAndEmptySizesHaveNone() {
        let bounds = CGSize(width: 10_000, height: 500)
        XCTAssertEqual(LoomWallpaperBackground.tileRects(bounds: bounds, image: CGSize(width: 1, height: 500), tiled: true, fromBottom: false).count, 256)
        XCTAssertEqual(LoomWallpaperBackground.tileRects(bounds: bounds, image: .zero, tiled: true, fromBottom: false), [])
        XCTAssertEqual(LoomWallpaperBackground.tileRects(bounds: .zero, image: CGSize(width: 10, height: 10), tiled: true, fromBottom: true), [])
    }

    func testTableBackgroundImagesFillFitAndCenter() {
        let area = CGSize(width: 101, height: 50)
        XCTAssertEqual(LoomWallpaperBackground.aspectFilled(CGSize(width: 20, height: 20), in: area), CGSize(width: 101, height: 101))
        XCTAssertEqual(LoomWallpaperBackground.aspectFilled(.zero, in: area), area)
        XCTAssertEqual(LoomWallpaperBackground.fitted(CGSize(width: 200, height: 100), in: CGSize(width: 32, height: 32)), CGSize(width: 32, height: 16))
        XCTAssertEqual(LoomWallpaperBackground.fitted(.zero, in: area), .zero)
        XCTAssertEqual(LoomWallpaperBackground.centered(CGSize(width: 50, height: 61), in: area), CGRect(x: 25, y: -6, width: 50, height: 61))
    }
}
