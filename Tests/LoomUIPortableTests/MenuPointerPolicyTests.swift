@testable import LoomUI
import XCTest

final class MenuPointerPolicyTests: XCTestCase {
    func testLeavingAHoverMenuSchedulesOneCloseAndReturningCancelsIt() {
        XCTAssertEqual(LoomMenuPointerPolicy.hoverClose(inside: false, pending: false), .schedule)
        XCTAssertEqual(LoomMenuPointerPolicy.hoverClose(inside: false, pending: true), .keep)
        XCTAssertEqual(LoomMenuPointerPolicy.hoverClose(inside: true, pending: true), .cancel)
        XCTAssertEqual(LoomMenuPointerPolicy.hoverClose(inside: true, pending: false), .keep)
    }

    func testSubmenuClosesOnlyWhenThePointerLeftItAndItsParentRow() {
        func closes(_ index: Int = 1, parentRow: Int? = 2, overSubmenu: Bool = false, pointer: Int?) -> Bool {
            LoomMenuPointerPolicy.closesSubmenu(at: index, parentRow: parentRow, overSubmenu: overSubmenu, rowUnderPointer: pointer)
        }
        XCTAssertTrue(closes(pointer: 3))
        XCTAssertTrue(closes(pointer: nil))
        XCTAssertFalse(closes(pointer: 2))
        XCTAssertFalse(closes(overSubmenu: true, pointer: 3))
        XCTAssertFalse(closes(0, pointer: 3))
        XCTAssertTrue(closes(parentRow: nil, pointer: nil))
    }

    func testParentRowsAreNotSearchedWhileThePointerIsOverTheSubmenu() {
        var searches = 0
        func row() -> Int? {
            searches += 1
            return 0
        }
        XCTAssertFalse(LoomMenuPointerPolicy.closesSubmenu(at: 1, parentRow: 2, overSubmenu: true, rowUnderPointer: row()))
        XCTAssertFalse(LoomMenuPointerPolicy.closesSubmenu(at: 0, parentRow: 2, overSubmenu: false, rowUnderPointer: row()))
        XCTAssertEqual(searches, 0)
        XCTAssertTrue(LoomMenuPointerPolicy.closesSubmenu(at: 2, parentRow: 2, overSubmenu: false, rowUnderPointer: row()))
        XCTAssertEqual(searches, 1)
    }

    func testEventsOverTheTransparentPartOfTheHostGoToTheWindowBelow() {
        let expected: [(LoomMenuEventPolicy.EventKind, LoomMenuPointerPolicy.Forwarding)] = [
            (.leftMouseDown, .click), (.leftMouseUp, .click), (.rightMouseDown, .click), (.rightMouseUp, .click),
            (.otherMouseDown, .click), (.mouseMoved, .move), (.scrollWheel, .wheel),
        ]
        for (event, forwarding) in expected {
            XCTAssertEqual(LoomMenuPointerPolicy.forwarding(event, hitsMenu: false), forwarding)
            XCTAssertEqual(LoomMenuPointerPolicy.forwarding(event, hitsMenu: true), .keep)
        }
    }

    func testKeysAndCrossingEventsStayWithTheHostWithoutAHitTest() {
        var hitTests = 0
        func hit() -> Bool {
            hitTests += 1
            return false
        }
        for event in [.keyDown(53), .mouseEntered, .mouseExited, .other] as [LoomMenuEventPolicy.EventKind] {
            XCTAssertEqual(LoomMenuPointerPolicy.forwarding(event, hitsMenu: hit()), .keep)
        }
        XCTAssertEqual(hitTests, 0)
    }
}
