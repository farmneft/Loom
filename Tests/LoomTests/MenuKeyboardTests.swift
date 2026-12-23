import LoomCore
import XCTest

final class MenuKeyboardTests: XCTestCase {
    private let copy = LoomMenuEntry(title: "Copy")
    private let paste = LoomMenuEntry(title: "Paste", enabled: false)
    private let more = LoomMenuEntry(title: "More", submenu: [LoomMenuEntry(title: "Rename")])
    private let separator = LoomMenuEntry(title: "", separator: true)

    private func key(_ name: String?, _ characters: String = "", command: Bool = false, isRepeat: Bool = false, shortcut: String? = nil) -> LoomMenuKeyPress {
        LoomMenuKeyPress(key: name, characters: characters, command: command, isRepeat: isRepeat,
                         returnKey: LoomMenuNavigation.ReturnKey(command ? .command : []), shortcut: shortcut)
    }

    func testEscapeLeavesAnOpenSubmenuBeforeItClosesTheMenu() {
        var plain = LoomMenuKeyboard(submenus: false), nested = LoomMenuKeyboard(submenus: true)
        XCTAssertEqual(plain.press(key("escape"), entries: [copy], selected: nil, parentRow: 2), .close)
        XCTAssertEqual(nested.press(key("escape"), entries: [copy], selected: nil, parentRow: 2), .back(to: 2))
        XCTAssertEqual(nested.press(key("escape"), entries: [copy], selected: 0), .close)
    }

    func testSideArrowsFollowTheReadingDirection() {
        var keyboard = LoomMenuKeyboard(submenus: true)
        for (forward, back, rtl) in [("right", "left", false), ("left", "right", true)] {
            XCTAssertEqual(keyboard.press(key(forward), entries: [copy, more], selected: 1, parentRow: 0, rtl: rtl), .activate(1))
            XCTAssertEqual(keyboard.press(key(back), entries: [copy, more], selected: 1, parentRow: 0, rtl: rtl), .back(to: 0))
            XCTAssertEqual(keyboard.press(key(back), entries: [copy, more], selected: 1, rtl: rtl), .pass)
        }
        var plain = LoomMenuKeyboard(submenus: false)
        XCTAssertEqual(plain.press(key("right"), entries: [more], selected: 0), .pass)
        XCTAssertEqual(plain.press(key("left"), entries: [more], selected: 0, parentRow: 0), .pass)
    }

    func testForwardArrowOpensTheSelectedRowOrElseTheHoveredOne() {
        var keyboard = LoomMenuKeyboard(submenus: true)
        let lazy = LoomMenuEntry(title: "Folders", loadSubmenu: { _ in })
        XCTAssertEqual(keyboard.press(key("right"), entries: [copy, lazy], selected: nil, hovered: 1), .activate(1))
        XCTAssertEqual(keyboard.press(key("right"), entries: [copy, lazy], selected: 0, hovered: 1), .consume)
        XCTAssertEqual(keyboard.press(key("right"), entries: [copy, lazy], selected: 2), .consume)
        XCTAssertEqual(keyboard.press(key("right"), entries: [copy, lazy], selected: nil), .consume)
    }

    func testVerticalArrowsWrapFromTheHoveredRowOnlyWithSubmenuKeys() {
        let entries = [copy, paste, separator, more]
        var plain = LoomMenuKeyboard(submenus: false), nested = LoomMenuKeyboard(submenus: true)
        XCTAssertEqual(plain.press(key("down"), entries: entries, selected: nil, hovered: 1), .select(0))
        XCTAssertEqual(plain.press(key("down"), entries: entries, selected: 0), .select(1))
        XCTAssertEqual(plain.press(key("down"), entries: entries, selected: 3), .select(3))
        XCTAssertEqual(plain.press(key("up"), entries: entries, selected: nil), .select(3))
        XCTAssertEqual(nested.press(key("down"), entries: entries, selected: nil, hovered: 0), .select(3))
        XCTAssertEqual(nested.press(key("down"), entries: entries, selected: 3, hovered: 0), .select(0))
        XCTAssertEqual(nested.press(key("up"), entries: entries, selected: 0), .select(3))
        XCTAssertEqual(nested.press(key("down"), entries: [paste, separator], selected: 0), .select(nil))
    }

    func testTypingExtendsTheSearchUntilItEnds() {
        let entries = [LoomMenuEntry(title: "New Window"), LoomMenuEntry(title: "New Folder"), LoomMenuEntry(title: "Folder")]
        var keyboard = LoomMenuKeyboard(submenus: false)
        XCTAssertEqual(keyboard.press(key("space", " "), entries: entries, selected: nil), .consume)
        XCTAssertEqual(keyboard.press(key("space", " ", command: true), entries: entries, selected: nil), .pass)
        for character in ["n", "E", "w"] {
            XCTAssertEqual(keyboard.press(key(nil, character), entries: entries, selected: nil), .search(0))
        }
        XCTAssertEqual(keyboard.press(key("space", " "), entries: entries, selected: 0), .search(0))
        XCTAssertEqual(keyboard.press(key(nil, "f"), entries: entries, selected: 0), .search(1))
        XCTAssertEqual(keyboard.press(key(nil, "x"), entries: entries, selected: 1), .search(nil))
        XCTAssertEqual(keyboard.press(key(nil, "f"), entries: entries, selected: 1), .search(nil))
        keyboard.endSearch()
        XCTAssertEqual(keyboard.press(key(nil, "f"), entries: entries, selected: 1), .search(2))
        XCTAssertEqual(keyboard.press(key(nil, "."), entries: entries, selected: 2), .pass)
    }

    func testEnteringOrLeavingASubmenuStartsANewSearch() {
        let entries = [LoomMenuEntry(title: "Mute", enabled: false), LoomMenuEntry(title: "Mark"), more]
        var plain = LoomMenuKeyboard(submenus: false), nested = LoomMenuKeyboard(submenus: true)
        XCTAssertEqual(plain.press(key(nil, "m"), entries: entries, selected: nil), .search(0))
        XCTAssertEqual(nested.press(key(nil, "m"), entries: entries, selected: nil), .search(1))
        XCTAssertEqual(nested.press(key("right"), entries: entries, selected: 1), .consume)
        XCTAssertEqual(nested.press(key(nil, "o"), entries: entries, selected: 1), .search(2))
        XCTAssertEqual(nested.press(key("right"), entries: entries, selected: 2), .activate(2))
        XCTAssertEqual(nested.press(key(nil, "r"), entries: more.submenu, selected: 0, parentRow: 2), .search(0))
        XCTAssertEqual(nested.press(key("left"), entries: more.submenu, selected: 0, parentRow: 2), .back(to: 2))
        XCTAssertEqual(nested.press(key(nil, "m"), entries: entries, selected: 2), .search(1))
    }

    func testReturnRunsTheSelectedRowAndIsNeverPassedOn() {
        let entries = [copy, paste, LoomMenuEntry(title: "Send", key: "⌘↩")]
        var keyboard = LoomMenuKeyboard(submenus: false)
        XCTAssertEqual(keyboard.press(key("return", "\r"), entries: entries, selected: 0), .activate(0))
        XCTAssertEqual(keyboard.press(key("return", "\r"), entries: entries, selected: 1), .consume)
        XCTAssertEqual(keyboard.press(key("return", "\r"), entries: entries, selected: nil), .consume)
        XCTAssertEqual(keyboard.press(key("return", "\r", command: true), entries: entries, selected: 0), .activate(2))
        XCTAssertEqual(keyboard.press(key("return", "\r", command: true, isRepeat: true), entries: entries, selected: 0), .consume)
        let released = LoomMenuKeyPress(key: "return", characters: "\r", command: false, isRepeat: false, returnKey: nil, shortcut: nil)
        XCTAssertEqual(keyboard.press(released, entries: entries, selected: 0), .consume)
    }

    func testShortcutsRunBeforeTheSearchAndOtherCommandKeysPass() {
        var keyboard = LoomMenuKeyboard(submenus: false)
        XCTAssertEqual(keyboard.press(key(nil, "c", command: true, shortcut: "⌘C"), entries: [copy], selected: nil), .shortcut("⌘C"))
        XCTAssertEqual(keyboard.press(key(nil, "c", command: true), entries: [copy], selected: nil), .pass)
        XCTAssertEqual(keyboard.press(key("home"), entries: [copy], selected: nil), .pass)
        XCTAssertEqual(keyboard.press(key(nil, "c"), entries: [copy], selected: nil), .search(0))
    }

    func testAHostThatOnlyNamesItsKeysMovesAndPicks() {
        var keyboard = LoomMenuKeyboard(submenus: true)
        XCTAssertEqual(keyboard.press(LoomMenuKeyPress(key: "down"), entries: [paste, copy], selected: nil), .select(1))
        XCTAssertEqual(keyboard.press(LoomMenuKeyPress(key: "return"), entries: [paste, copy], selected: 1), .activate(1))
        XCTAssertEqual(keyboard.press(LoomMenuKeyPress(key: "escape"), entries: [paste, copy], selected: 1), .close)
        XCTAssertEqual(keyboard.press(LoomMenuKeyPress(key: nil), entries: [paste, copy], selected: 1), .pass)
    }

    func testReturnAndKeypadEnterActivateOnPressButNotOnRelease() {
        var keyboard = LoomMenuKeyboard(submenus: false)
        let silent = LoomMenuEntry(title: "Silent", key: "⇧⌘↩")
        for keyCode in [36, 76] as [UInt16] {
            let press = LoomMenuKeyPress(keyCode: keyCode, characters: "\r", modifiers: [.command, .shift, .capsLock, .numericPad], isRepeat: false)
            XCTAssertEqual(keyboard.press(press, entries: [copy, silent], selected: 0), .activate(1))
            let release = LoomMenuKeyPress(keyCode: keyCode, characters: "\r", modifiers: [.command, .shift], isRepeat: false, isDown: false)
            XCTAssertEqual(keyboard.press(release, entries: [copy, silent], selected: 0), .consume)
            let held = LoomMenuKeyPress(keyCode: keyCode, characters: "\r", modifiers: [.command, .shift], isRepeat: true)
            XCTAssertEqual(keyboard.press(held, entries: [copy, silent], selected: 0), .consume)
        }
    }

    func testCommandShortcutsFollowTheLayoutAndFallBackToTheKeyPosition() {
        func shortcut(_ keyCode: UInt16, _ characters: String, _ modifiers: LoomModifierFlags = .command) -> String? {
            LoomMenuNavigation.commandKey(keyCode: keyCode, characters: characters, modifiers: modifiers)
        }
        for (keyCode, label) in [(1, "⌘S"), (8, "⌘C"), (14, "⌘E"), (15, "⌘R")] as [(UInt16, String)] {
            XCTAssertEqual(shortcut(keyCode, "ы"), label)
            XCTAssertEqual(shortcut(keyCode, ""), label)
            XCTAssertNil(shortcut(keyCode, "x"))
            XCTAssertNil(shortcut(keyCode, "c", []))
            XCTAssertNil(shortcut(keyCode, "c", [.command, .shift]))
        }
        XCTAssertEqual(shortcut(34, "c", [.command, .capsLock]), "⌘C")
        XCTAssertNil(shortcut(0, "ф"))
        var keyboard = LoomMenuKeyboard(submenus: false)
        let press = LoomMenuKeyPress(keyCode: 8, characters: "с", modifiers: .command, isRepeat: false)
        XCTAssertEqual(keyboard.press(press, entries: [copy], selected: nil), .shortcut("⌘C"))
    }

    func testKeyCodesMoveTheSelectionAndLettersSearch() {
        var keyboard = LoomMenuKeyboard(submenus: false)
        XCTAssertEqual(keyboard.press(LoomMenuKeyPress(keyCode: 125, characters: "\u{F701}", modifiers: [.numericPad, .function], isRepeat: false), entries: [copy, more], selected: 0), .select(1))
        XCTAssertEqual(keyboard.press(LoomMenuKeyPress(keyCode: 53, characters: "\u{1B}", modifiers: [], isRepeat: false), entries: [copy, more], selected: 0), .close)
        XCTAssertEqual(keyboard.press(LoomMenuKeyPress(keyCode: 46, characters: "m", modifiers: [], isRepeat: false), entries: [copy, more], selected: 0), .search(1))
    }
}
