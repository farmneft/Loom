@testable import LoomDesktop
import LoomCompiler
import LoomCore
import XCTest

final class WheelTests: XCTestCase {
    func testOnScrollAndSwallowsScrollStopTheWheel() throws {
        let list = """
        ScrollView {
            VStack(spacing: 0) {
                Rect().frame(width: 100, height: 50).onScroll { emit("wheel") }
                Rect().frame(width: 100, height: 400)
            }
        }.frame(width: 100, height: 100)
        """
        func wheel(_ source: String, at y: CGFloat) throws -> (offset: CGFloat?, events: [String]) {
            let size = CGSize(width: 100, height: 100), point = CGPoint(x: 50, y: y)
            let screen = try Screen(document: try LoomCompiler.compile(source), title: "", size: size, state: [:])
            var events: [String] = []
            screen.emitted = { name, _ in
                events.append(name)
                return true
            }
            screen.frame(size, scale: 1, time: 0)
            screen.scroll(point, dx: 0, dy: -20, precise: true)
            return (screen.hit(point) { $0.kind == .scroll }?.element.scrollOffset.y, events)
        }

        let handled = try wheel(list, at: 25)
        XCTAssertEqual(handled.offset, 0)
        XCTAssertEqual(handled.events, ["wheel"])
        let passed = try wheel(list, at: 75)
        XCTAssertGreaterThan(try XCTUnwrap(passed.offset), 0)

        let covered = "ZStack { \(list)\nRect().frame(width: 100, height: 100).swallowsScroll() }"
        XCTAssertEqual(try wheel(covered, at: 75).offset, 0)

        let below = "ZStack { Rect().frame(width: 100, height: 100).onScroll { emit(\"wheel\") }.yieldsToControls()\n\(list) }"
        let yielded = try wheel(below, at: 75)
        XCTAssertGreaterThan(try XCTUnwrap(yielded.offset), 0)
        XCTAssertEqual(yielded.events, [])
    }

    func testATrackpadGestureBeginsAndEndsInItsView() throws {
        let document = try LoomCompiler.compile("""
        VStack(spacing: 0) {
            Rect().frame(width: 100, height: 50).onScroll { emit("scroll", phase, dy, momentum) }
            ScrollView { Rect().frame(width: 100, height: 400) }.frame(width: 100, height: 50)
        }
        """)
        let size = CGSize(width: 100, height: 100), view = CGPoint(x: 50, y: 25), list = CGPoint(x: 50, y: 75)
        let screen = try Screen(document: document, title: "", size: size, state: [:])
        var events: [String] = [], now = 0.0
        screen.clock.uptime = { now }
        screen.emitted = { _, args in events.append(args.map(\.text).joined(separator: " ")); return true }
        func seen(_ steps: () -> Void) -> [String] {
            events = []
            steps()
            return events
        }
        func move(_ points: CGPoint..., precise: Bool = true) {
            for p in points {
                now += 0.1
                screen.scroll(p, dx: 0, dy: -8, precise: precise)
            }
        }
        func offset() -> CGFloat? { screen.hit(list) { $0.kind == .scroll }?.element.scrollOffset.y }
        screen.frame(size, scale: 1, time: 0)
        XCTAssertEqual(seen { move(view, list, view); _ = screen.lift() }, ["began -8 false", "changed -8 false", "changed -8 false", "ended 0 false"])
        XCTAssertEqual(offset(), 0)
        XCTAssertEqual(seen { move(list, view, list); _ = screen.lift() }, [])
        XCTAssertEqual(offset(), 16)
        XCTAssertEqual(seen { move(view); screen.frame(size, scale: 1, time: now + 0.2) }, ["began -8 false"])
        XCTAssertEqual(seen { screen.frame(size, scale: 1, time: now + 0.3); _ = screen.lift() }, ["ended 0 false"])
        XCTAssertEqual(seen { move(view); screen.exit() }, ["began -8 false", "cancelled 0 false"])
        XCTAssertEqual(seen { move(view, view, precise: false); _ = screen.lift() }, [" -8 false", " -8 false"])
    }
}
