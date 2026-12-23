import XCTest
@testable import LoomUI

final class SearchImagesTests: XCTestCase {
    func testPlaceholderRasterRoundsTheTextUpAndPadsItsSides() {
        let raster = LoomSearchPlaceholderRaster(lineWidth: 40.2, lineHeight: 15, baseline: 13, scale: 1.5)
        XCTAssertEqual(raster.size, CGSize(width: 45, height: 15))
        XCTAssertEqual(raster.pixelWidth, 68)
        XCTAssertEqual(raster.pixelHeight, 23)
        XCTAssertEqual(raster.textPosition, CGPoint(x: 2, y: 13))
        XCTAssertTrue(raster.isDrawable)
    }

    func testPlaceholderRasterWithoutPixelsIsNotDrawn() {
        let empty = LoomSearchPlaceholderRaster(lineWidth: 0, lineHeight: 0, baseline: 0, scale: 2)
        XCTAssertEqual(empty.size, CGSize(width: 4, height: 0))
        XCTAssertFalse(empty.isDrawable)
        XCTAssertFalse(LoomSearchPlaceholderRaster(lineWidth: 10, lineHeight: 15, baseline: 13, scale: 0).isDrawable)
    }

    func testImageNamesChangeWithEveryUpdate() {
        var names = LoomSearchImageNames()
        XCTAssertEqual(names.search, "")
        names.advance(hasPlaceholder: true)
        XCTAssertEqual(names.search, "loom.search.icon.1")
        XCTAssertEqual(names.clear, "loom.search.clear.1")
        XCTAssertEqual(names.placeholder, "loom.search.placeholder.1")
        XCTAssertTrue(LoomSearchImageNames.owns(names.placeholder))
        names.advance(hasPlaceholder: false)
        XCTAssertEqual(names.search, "loom.search.icon.2")
        XCTAssertEqual(names.placeholder, "")
        XCTAssertFalse(LoomSearchImageNames.owns(names.placeholder))
        XCTAssertFalse(LoomSearchImageNames.owns("icon.searchClear"))
    }

    func testImageSizeNeverScalesUp() {
        XCTAssertEqual(LoomSearchFieldGeometry.imageSize(pixelWidth: 40, pixelHeight: 30, scale: 2), CGSize(width: 20, height: 15))
        XCTAssertEqual(LoomSearchFieldGeometry.imageSize(pixelWidth: 40, pixelHeight: 30, scale: 0.5), CGSize(width: 40, height: 30))
    }

    func testChromeColorsAreClampedLowercaseHex() {
        XCTAssertEqual(loomFormatRGBAHex(red: 1.2, green: -0.5, blue: 0.5, alpha: 0.7, uppercase: false), "#ff0080b3")
    }
}
