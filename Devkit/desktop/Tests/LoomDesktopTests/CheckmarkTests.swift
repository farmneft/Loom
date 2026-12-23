@testable import LoomDesktop
import LoomCompiler
import LoomCore
import XCTest

final class CheckmarkTests: XCTestCase {
    private let size = CGSize(width: 100, height: 100)
    private var time = 0.0

    private func open(_ on: Bool) throws -> Screen {
        try Screen(document: LoomCompiler.compile("""
        state on = false
        ZStack { Image("circle").checkmark("check").selected(on).frame(width: 20, height: 20) }.fillWidth().fillHeight()
        """), title: "", size: size, state: ["on": .bool(on)])
    }

    private func painted(_ screen: Screen, after seconds: Double) -> [(name: String, width: Double, opacity: Double)] {
        var log: [(name: String, width: Double, opacity: Double)] = []
        screen.draw { name, canvas, rect in
            let bounds = canvas.t.bounds(rect)
            XCTAssertEqual(bounds.midX, 50, accuracy: 0.001)
            XCTAssertEqual(bounds.midY, 50, accuracy: 0.001)
            log.append((name, Double(bounds.width), canvas.alpha))
            return true
        }
        time += seconds
        screen.frame(size, scale: 1, time: time)
        return log
    }

    func testASelectedPictureIsDrawnWithItsCheckmark() throws {
        let screen = try open(true), shown = painted(screen, after: 0)
        XCTAssertEqual(shown.map(\.name), ["circle", "check"])
        XCTAssertEqual(shown.map(\.width), [20, 20])
        XCTAssertEqual(shown.map(\.opacity), [1, 1])
        XCTAssertEqual(painted(try open(false), after: 0).map(\.name), ["circle"])
    }

    func testTheCheckmarkPopsInAndOut() throws {
        let screen = try open(false)
        _ = painted(screen, after: 0)
        screen.runtime.set("on", .bool(true))
        _ = painted(screen, after: 1)
        let half = try XCTUnwrap(painted(screen, after: 0.05).last)
        XCTAssertEqual(half.name, "check")
        XCTAssertTrue((4..<20).contains(half.width) && (0.1..<1).contains(half.opacity), "\(half)")
        XCTAssertGreaterThan(try XCTUnwrap(painted(screen, after: 0.1).last).width, 20)
        let landed = try XCTUnwrap(painted(screen, after: 1).last)
        XCTAssertEqual(landed.width, 20)
        screen.runtime.set("on", .bool(false))
        _ = painted(screen, after: 0)
        XCTAssertLessThan(try XCTUnwrap(painted(screen, after: 0.1).last).opacity, 1)
        XCTAssertEqual(painted(screen, after: 1).map(\.name), ["circle"])
    }
}
