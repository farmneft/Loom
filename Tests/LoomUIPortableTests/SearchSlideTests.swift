import LoomCore
import XCTest
@testable import LoomUI

final class SearchSlideTests: XCTestCase {
    func testFocusSlidesTheHolderAndTheEditorFromTheDrawnPosition() {
        let slide = LoomSearchSlide(from: 80, to: 10, presentedX: 55, animated: true, state: .focus)
        XCTAssertTrue(slide.moves)
        XCTAssertEqual(slide.offset, 45)
        XCTAssertEqual(slide.input, .slides)
        XCTAssertEqual(LoomSearchSlide(from: 80, to: 10, presentedX: nil, animated: true, state: .focus).offset, 70)
    }

    func testClosingSlidesTheHolderAndStopsTheEditor() {
        let slide = LoomSearchSlide(from: 10, to: 80, presentedX: nil, animated: true, state: .none)
        XCTAssertEqual(slide.offset, -70)
        XCTAssertEqual(slide.input, .stops)
    }

    func testMoveWithoutAnimationStopsBothSlides() {
        for state in [LoomSearchFieldState.none, .focus] {
            let slide = LoomSearchSlide(from: 80, to: 10, presentedX: { XCTFail("read the drawn position"); return 55 }(), animated: false, state: state)
            XCTAssertTrue(slide.moves)
            XCTAssertNil(slide.offset)
            XCTAssertEqual(slide.input, .stops)
        }
    }

    func testUnmovedHolderKeepsARunningSlide() {
        for state in [LoomSearchFieldState.none, .focus] {
            let slide = LoomSearchSlide(from: 10, to: 10, presentedX: 55, animated: true, state: state)
            XCTAssertFalse(slide.moves)
            XCTAssertNil(slide.offset)
            XCTAssertEqual(slide.input, .keeps)
        }
    }

    func testEditorContinuesFromItsRenderedOffset() {
        XCTAssertEqual(LoomSearchSlide.offset(from: 80, rendered: -12, to: 30), 38)
    }

    func testEditorFillsTheFieldAndGrowsWithItsText() {
        let field = CGSize(width: 100, height: 20)
        XCTAssertEqual(LoomSearchFieldGeometry.editorSize(text: CGSize(width: 90, height: 16), in: field), CGSize(width: 100, height: 16))
        XCTAssertEqual(LoomSearchFieldGeometry.editorSize(text: CGSize(width: 91, height: 16), in: field), CGSize(width: 101, height: 16))
    }
}
