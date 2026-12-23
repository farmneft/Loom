@testable import LoomDesktop
import LoomCompiler
import LoomCore
import LoomGeometry
import XCTest

final class OverlayEffectTests: XCTestCase {
    private let size = CGSize(width: 300, height: 300)
    private var events: [String] = []

    private func open(_ call: String, draws: Bool, rightToLeft: Bool = false) throws -> Screen {
        events = []
        let screen = try Screen(document: LoomCompiler.compile("""
        import effects
        state flying = false
        on go() { flying = true; \(call) }
        on landed() { flying = false; emit("landed") }
        ZStack(alignment: .topLeading) {
            Rect().frame(width: 40, height: 40).offset(x: 200, y: 40).opacity(flying ? 0 : 1).id("status")
            Rect().frame(width: 10, height: 10).hidden().id("gone")
        }.frame(width: 300, height: 300)
        """), title: "", size: size, state: [:], rightToLeft: rightToLeft)
        screen.clock.uptime = { 0 }
        screen.emitted = { [unowned self] name, _ in
            events.append(name)
            return true
        }
        if draws { screen.draw { _, _, _ in true } }
        screen.frame(size, scale: 1, time: 0)
        screen.send("go")
        return screen
    }

    private func painted(_ screen: Screen, at time: Double) -> [CGRect] {
        var rects: [CGRect] = []
        screen.draw { name, _, rect in
            if name == "sticker:1" { rects.append(rect) }
            return true
        }
        screen.frame(size, scale: 1, time: time)
        return rects
    }

    func testAnEffectWithoutAPictureFinishesAtOnce() throws {
        for call in [#"effects.fly("sticker:1", [20, 260, 20, 20], "status", ["then": "landed"])"#, #"effects.play("sticker:1", "status", ["then": "landed"])"#] {
            let screen = try open(call, draws: false)
            screen.frame(size, scale: 1, time: 0.01)
            XCTAssertEqual(events, ["landed"], call)
            XCTAssertEqual(screen.runtime.value(of: "flying"), .bool(false))
            XCTAssertNil(screen.painter.wake)
        }
    }

    func testAFlightFollowsTheParabolaAndFinishesOnLanding() throws {
        let screen = try open(#"effects.fly("sticker:1", [20, 260, 20, 20], "status", ["then": "landed", "size": 26])"#, draws: true)
        let path = LoomFlightPath.points(from: CGPoint(x: 30, y: 270), to: CGPoint(x: 220, y: 60), elevation: 50)
        for (time, side) in [(0.0, 26.0), (0.05, 39), (0.1, 52), (0.15, 39)] {
            let rect = try XCTUnwrap(painted(screen, at: time).first), center = try XCTUnwrap(LoomFlightPath.point(on: path, at: time / 0.2))
            XCTAssertEqual(rect.width, side, accuracy: 0.001)
            XCTAssertEqual(rect.midX, center.x, accuracy: 0.001)
            XCTAssertEqual(rect.midY, center.y, accuracy: 0.001)
            XCTAssertNotNil(screen.painter.wake)
        }
        XCTAssertEqual(events, [])
        XCTAssertEqual(painted(screen, at: 0.21), [])
        XCTAssertEqual(events, ["landed"])
    }

    func testAPlayedEffectStaysAtItsAnchor() throws {
        for (rightToLeft, x) in [(false, 186.0), (true, 34)] {
            let screen = try open(#"effects.play("sticker:1", "status", ["then": "landed", "size": 80, "anchor": "trailing", "inset": 14, "duration": 1])"#, draws: true, rightToLeft: rightToLeft)
            XCTAssertEqual(painted(screen, at: 0), [CGRect(x: x, y: 20, width: 80, height: 80)])
            XCTAssertEqual(painted(screen, at: 0.9).count, 1)
            XCTAssertEqual(painted(screen, at: 1.1), [])
            XCTAssertEqual(events, ["landed"])
        }
    }

    func testAFlightThatCannotStartFinishesAtOnce() throws {
        let missing = [#""sticker:1", "nobody", "status""#, #""sticker:1", [1, 2], "status""#, #""sticker:1", [0, 0, 9, 9], "nobody""#, #""sticker:1", [0, 0, 9, 9], "gone""#]
        for arguments in missing {
            let screen = try open("effects.fly(\(arguments), [\"then\": \"landed\"])", draws: true)
            XCTAssertEqual(painted(screen, at: 0.01), [], arguments)
            XCTAssertEqual(events, ["landed"], arguments)
        }
        LoomStandardLibrary.reduceMotionOverride = true
        defer { LoomStandardLibrary.reduceMotionOverride = nil }
        let reduced = try open(#"effects.fly("sticker:1", [0, 0, 9, 9], "status", ["then": "landed"])"#, draws: true)
        XCTAssertEqual(painted(reduced, at: 0.01), [])
        XCTAssertEqual(events, ["landed"])
    }
}
