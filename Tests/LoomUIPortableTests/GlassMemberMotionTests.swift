import LoomCore
@testable import LoomUI
import XCTest

final class GlassMemberMotionTests: XCTestCase {
    private let old = CGRect(x: 0, y: 0, width: 40, height: 40), new = CGRect(x: 100, y: 0, width: 60, height: 40), shown = CGRect(x: 30, y: 0, width: 45, height: 40)

    private func next(from held: CGRect?, initialFrame: CGRect = .zero, start: Double, shown: CGRect? = nil) -> LoomGlassMemberStep {
        LoomGlassMemberStep.next(to: new, from: held, initialFrame: initialFrame, start: start, now: 10, visible: { shown })
    }

    func testANewMemberStartsWhereItsViewIs() {
        XCTAssertEqual(next(from: nil, initialFrame: new, start: 12), .settle(new))
        XCTAssertEqual(next(from: nil, initialFrame: old, start: 9), .follow(from: old))
        XCTAssertEqual(next(from: nil, initialFrame: old, start: 10), .follow(from: old))
        XCTAssertEqual(next(from: nil, initialFrame: old, start: 12, shown: shown), .wait(at: old, moves: true))
    }

    func testAMemberWaitsWhereItIsUntilItsViewMoves() {
        XCTAssertEqual(next(from: old, start: 10, shown: shown), .follow(from: nil))
        XCTAssertEqual(next(from: old, start: 12), .wait(at: old, moves: false))
        XCTAssertEqual(next(from: old, start: 12, shown: shown), .wait(at: shown, moves: true))
    }

    func testAPressScalesEveryMemberAroundThePressedView() {
        let anchor = CGPoint(x: 100, y: 50), frame = CGRect(x: 110, y: 40, width: 30, height: 60)
        let scaled = LoomGlassMemberPress.scaled(frame, by: 1.5, around: anchor)
        XCTAssertEqual(scaled, CGRect(x: 115, y: 35, width: 45, height: 90))
        XCTAssertEqual(LoomGlassMemberPress.scaled(frame, by: 1, around: anchor), frame)
        let offset = LoomGlassMemberPress.offset(of: frame, around: anchor, scaleX: 1.5, scaleY: 1.5)
        XCTAssertEqual(CGPoint(x: frame.midX + offset.x, y: frame.midY + offset.y), CGPoint(x: scaled.midX, y: scaled.midY))
        XCTAssertEqual(LoomGlassMemberPress.offset(of: frame, around: anchor, scaleX: 2, scaleY: 1), CGPoint(x: 25, y: 0))
    }

    func testAPressMovesOnlyMembersInsideItWhoseScaleChanges() {
        XCTAssertTrue(LoomGlassMemberPress.changes(from: 1, to: 1.1, holds: true))
        XCTAssertFalse(LoomGlassMemberPress.changes(from: 1, to: 1.1, holds: false))
        XCTAssertFalse(LoomGlassMemberPress.changes(from: 1.1, to: 1.1, holds: { XCTFail(); return true }()))
    }

    func testOnlyLayersThatAreStillPlacedSpringFromWhereTheyWereShown() {
        final class Layer {}
        let first = Layer(), second = Layer(), added = Layer()
        let kept = LoomGlassMemberPress.kept([(first, 1), (second, 2)], in: [added, second])
        XCTAssertEqual(kept.map(\.frame), [2])
        XCTAssertTrue(kept.first?.layer === second)
        XCTAssertTrue(LoomGlassMemberPress.kept([(first, 1)], in: []).isEmpty)
    }

    func testThePlacementSpringPlaysInItsDurationWhateverItTakesToSettle() {
        let spring = LoomGlassMemberPress.Spring.placement
        XCTAssertEqual(spring, .init(mass: 5, stiffness: 900, damping: 88, duration: 0.3))
        XCTAssertEqual(spring.speed(settling: 0.3), 1)
        XCTAssertEqual(spring.speed(settling: 1.2), 4, accuracy: 0.0001)
    }
}
