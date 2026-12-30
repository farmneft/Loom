import Foundation
import LoomCore
import XCTest

final class GlassTiersTests: XCTestCase {
    private struct Glass: Equatable {
        let name: String
        var tint = 0
    }

    private func frame(_ x: CGFloat, _ width: CGFloat = 20) -> CGRect { CGRect(x: x, y: 0, width: width, height: 20) }

    private func add(_ name: String, _ frame: CGRect, tint: Int = 0, capacity: Int = 16, to tiers: inout LoomGlassTiers<Glass>) -> Bool {
        tiers.add(Glass(name: name, tint: tint), frame: frame, capacity: capacity) { $0.tint == tint }
    }

    private func names(_ tiers: LoomGlassTiers<Glass>) -> [[String]] { tiers.tiers.map { $0.map(\.name) } }

    func testGlassOnGlassGoesToTheContainerAbove() {
        var tiers = LoomGlassTiers<Glass>()
        XCTAssertTrue(add("card", frame(0, 100), to: &tiers))
        XCTAssertTrue(add("pill", frame(70), to: &tiers))
        XCTAssertTrue(add("far", frame(200), to: &tiers))
        XCTAssertTrue(add("near", frame(220.4), to: &tiers))
        XCTAssertTrue(add("beside", frame(240.95), to: &tiers))
        XCTAssertEqual(names(tiers), [["card", "far", "beside"], ["pill", "near"]])
    }

    func testAGlassGoesAboveTheLastGlassItOverlaps() {
        var tiers = LoomGlassTiers<Glass>()
        XCTAssertTrue(add("a", frame(0), to: &tiers))
        XCTAssertTrue(add("b", frame(15), to: &tiers))
        XCTAssertTrue(add("c", frame(30), to: &tiers))
        XCTAssertFalse(add("d", frame(45), to: &tiers))
        XCTAssertTrue(add("e", frame(100), to: &tiers))
        XCTAssertEqual(names(tiers), [["a", "e"], ["b"], ["c"]])
    }

    func testAFourthGlassInAPileStaysAloneAndCoversTheNext() {
        var tiers = LoomGlassTiers<Glass>()
        for name in ["a", "b", "c"] { XCTAssertTrue(add(name, frame(0, 40), to: &tiers)) }
        XCTAssertFalse(add("d", frame(30, 40), to: &tiers))
        XCTAssertFalse(add("e", frame(60), to: &tiers))
        XCTAssertTrue(add("f", frame(80), to: &tiers))
        XCTAssertEqual(names(tiers), [["a", "f"], ["b"], ["c"]])
    }

    func testGlassOverEarlierContentStaysAlone() {
        var tiers = LoomGlassTiers<Glass>()
        tiers.cover(frame(0, 30))
        tiers.cover(CGRect(x: 100, y: 0, width: 0, height: 20))
        XCTAssertFalse(add("over", frame(20), to: &tiers))
        XCTAssertTrue(add("clear", frame(95), to: &tiers))
        tiers.cover(frame(90, 40))
        XCTAssertEqual(names(tiers), [["clear"]])
    }

    func testOnlyGlassThatSharesAPassSharesAContainer() {
        var tiers = LoomGlassTiers<Glass>()
        XCTAssertTrue(add("red", frame(0), tint: 1, to: &tiers))
        XCTAssertTrue(add("blue", frame(50), tint: 2, to: &tiers))
        XCTAssertTrue(add("red too", frame(100), tint: 1, to: &tiers))
        XCTAssertEqual(names(tiers), [["red", "red too"], ["blue"]])
        var full = LoomGlassTiers<Glass>()
        for index in 0..<7 { XCTAssertEqual(add("\(index)", frame(CGFloat(index) * 50), capacity: 2, to: &full), index < 6) }
        XCTAssertEqual(names(full), [["0", "1"], ["2", "3"], ["4", "5"]])
    }

    func testAGlassTakesTheFirstTierWithRoom() {
        func next(_ rooms: [Bool], blends: Bool = false, covered: Bool = false) -> LoomGlassTierChoice {
            LoomGlassTierChoice.next(blends: blends, tiers: rooms.count, limit: 3, hasRoom: { rooms[$0] }, isCovered: { covered })
        }
        XCTAssertEqual(next([]), .make)
        XCTAssertEqual(next([false, true, true]), .join(1))
        XCTAssertEqual(next([false, false]), .make)
        XCTAssertEqual(next([false, false, false]), .refuse)
        XCTAssertEqual(next([true], covered: true), .refuse)
        XCTAssertEqual(next([], covered: true), .refuse)
        XCTAssertEqual(next([], blends: true, covered: true), .make)
        XCTAssertEqual(next([false, true], blends: true, covered: true), .join(0))
    }

    func testAGlassGoesAboveEveryTierItOverlaps() {
        func next(_ rooms: [Bool]) -> LoomGlassTierChoice {
            LoomGlassTierChoice.next(blends: false, tiers: rooms.count, limit: 3, hasRoom: { rooms[$0] }, isCovered: { false })
        }
        XCTAssertEqual(next([true, false]), .make)
        XCTAssertEqual(next([true, false, true]), .join(2))
        XCTAssertEqual(next([true, true, false]), .refuse)
        XCTAssertEqual(next([false, true, false]), .refuse)
    }

    func testCoverageIsCheckedOnlyWhenATierIsLeft() {
        var asked = 0
        _ = LoomGlassTierChoice.next(blends: false, tiers: 3, limit: 3, hasRoom: { _ in false }, isCovered: { asked += 1; return false })
        _ = LoomGlassTierChoice.next(blends: true, tiers: 1, limit: 3, hasRoom: { _ in false }, isCovered: { asked += 1; return false })
        XCTAssertEqual(asked, 0)
        _ = LoomGlassTierChoice.next(blends: false, tiers: 1, limit: 3, hasRoom: { _ in true }, isCovered: { asked += 1; return false })
        XCTAssertEqual(asked, 1)
    }

    func testNeighboursNeedAGapAndUnplacedOnesDoNotCount() {
        func hasRoom(_ x: CGFloat, spacing: CGFloat) -> Bool {
            LoomGlassTierChoice.hasRoom(for: CGRect(x: 0, y: 0, width: 20, height: 20), beside: [CGRect.null, CGRect(x: x, y: 0, width: 20, height: 20)], spacing: spacing) { $0 }
        }
        XCTAssertFalse(hasRoom(20.4, spacing: 0))
        XCTAssertTrue(hasRoom(20.6, spacing: 0))
        XCTAssertFalse(hasRoom(28.4, spacing: 8))
        XCTAssertTrue(hasRoom(28.6, spacing: 8))
        XCTAssertTrue(LoomGlassTierChoice.hasRoom(for: CGRect(x: 0, y: 0, width: 20, height: 20), beside: [CGRect](), spacing: 8) { $0 })
    }
}
