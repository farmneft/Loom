@testable import LoomDesktop
import LoomCompiler
import LoomCore
import XCTest

final class AnimationTests: XCTestCase {
    private final class Stage {
        let painter: Painter
        let session: LoomLayoutSession
        var size = CGSize(width: 200, height: 200)

        init(_ source: String) throws {
            let document = try LoomCompiler.compile(source)
            let palette = try Palette(file: nil, name: "Day"), images = try Images(icons: nil, media: nil)
            let type = Typesetter(palette: palette, images: images)
            painter = Painter(type: type, images: images, document: document)
            session = LoomLayoutSession(document: document, measurer: type, visibleRowsOnly: true)
        }

        func find(_ id: String) -> Element? {
            func find(_ e: Element) -> Element? { e.style.id == id ? e : e.children.lazy.compactMap(find).first }
            return find(session.runtime.root)
        }

        @discardableResult
        func draw(_ time: Double, _ changes: [String: Value] = [:]) -> Double? {
            for (name, value) in changes { session.runtime.set(name, value) }
            let root = session.layout(in: size)
            painter.time = time
            return painter.paint(root, size: size, background: Ink(1, 1, 1))
        }

        @discardableResult
        func paint(_ time: Double, _ changes: [String: Value] = [:]) throws -> (look: Shown, wake: Double?) {
            let wake = draw(time, changes)
            return (painter.shown(try XCTUnwrap(find("box"))).look, wake)
        }
    }

    private func box(_ modifiers: String, state: String = "state on = false") throws -> Stage {
        try Stage("\(state)\nZStack(alignment: .topLeading) { Rect().fill(\"#ff0000\").frame(width: 40, height: 40)\(modifiers).id(\"box\") }.fillWidth().fillHeight()")
    }

    func testOpacityMovesBetweenBothStates() throws {
        let stage = try box(".opacity(on ? 1 : 0).animation(duration: 1, curve: \"linear\")")
        XCTAssertEqual(try stage.paint(0).look.opacity, 0)
        XCTAssertNil(try stage.paint(1).wake)
        let first = try stage.paint(2, ["on": .bool(true)])
        XCTAssertEqual(first.look.opacity, 0)
        XCTAssertNotNil(first.wake)
        XCTAssertEqual(try stage.paint(2.25).look.opacity, 0.25, accuracy: 1e-9)
        XCTAssertEqual(try stage.paint(2.75).look.opacity, 0.75, accuracy: 1e-9)
        let last = try stage.paint(3)
        XCTAssertEqual(last.look.opacity, 1)
        XCTAssertNil(last.wake)
    }

    func testAnInterruptedAnimationTurnsBackFromWhatItShows() throws {
        let stage = try box(".offset(x: on ? 100 : 0).animation(duration: 1, curve: \"linear\")")
        try stage.paint(0)
        try stage.paint(1, ["on": .bool(true)])
        XCTAssertEqual(try stage.paint(1.5, ["on": .bool(false)]).look.turn.x, 50, accuracy: 1e-9)
        XCTAssertEqual(try stage.paint(2).look.turn.x, 25, accuracy: 1e-9)
        XCTAssertEqual(try stage.paint(2.5).look.turn.x, 0)
    }

    func testFrameColorCornersAndTransformMoveTogether() throws {
        let stage = try Stage("""
        state on = false
        ZStack(alignment: .topLeading) {
            Rect().fill(on ? "#0000ff" : "#ff0000").frame(width: on ? 80 : 40, height: 40).cornerRadius(on ? 20 : 0)
                .scale(on ? 2 : 1).rotation(on ? 350 : 0).margin(leading: on ? 60 : 0)
                .animation(duration: 1, curve: "linear").id("box")
        }.fillWidth().fillHeight()
        """)
        try stage.paint(0)
        try stage.paint(1, ["on": .bool(true)])
        let look = try stage.paint(1.5).look
        XCTAssertEqual(look.frame, CGRect(x: 30, y: 0, width: 60, height: 40))
        XCTAssertEqual(look.radii, Radii(10))
        XCTAssertEqual(look.turn.sx, 1.5, accuracy: 1e-9)
        XCTAssertEqual(look.turn.angle, -5, accuracy: 1e-9)
        XCTAssertEqual(look.fill.ink, Ink(0.5, 0, 0.5))
    }

    func testAStrokeIsDrawnAlongItsPath() throws {
        let stage = try Stage("""
        state on = false
        ZStack { Path("M0 0 L100 0").stroke(start: on ? 0.5 : 0, end: on ? 1 : 0.2).border("#ff0000", 4).frame(width: 100, height: 4).animation(duration: 1, curve: "linear").id("box") }
        """)
        XCTAssertEqual(try stage.paint(0).look.trim.end, 0.2)
        try stage.paint(1, ["on": .bool(true)])
        let half = try stage.paint(1.5)
        XCTAssertEqual(half.look.trim.start, 0.25, accuracy: 1e-9)
        XCTAssertEqual(half.look.trim.end, 0.6, accuracy: 1e-9)
        XCTAssertNotNil(half.wake)
        let last = try stage.paint(2)
        XCTAssertEqual(last.look.trim, Trim(.record(["start": .double(0.5)])))
        XCTAssertNil(last.wake)
    }

    func testDelayAndSpringFollowTheCurve() throws {
        let delayed = try box(".opacity(on ? 1 : 0).animation(duration: 0.5, curve: \"linear\", delay: 0.5)")
        try delayed.paint(0)
        try delayed.paint(1, ["on": .bool(true)])
        let waiting = try delayed.paint(1.5)
        XCTAssertEqual(waiting.look.opacity, 0)
        XCTAssertNotNil(waiting.wake)
        XCTAssertEqual(try delayed.paint(1.75).look.opacity, 0.5, accuracy: 1e-9)
        let spring = try box(".offset(x: on ? 100 : 0).animation(.bouncy)")
        try spring.paint(0)
        try spring.paint(1, ["on": .bool(true)])
        let highest = try (0..<120).map { try spring.paint(1 + Double($0) / 120).look.turn.x }.max()
        XCTAssertGreaterThan(try XCTUnwrap(highest), 101)
    }

    func testAChangeWithoutADurationIsImmediate() throws {
        let stage = try box(".opacity(on ? 1 : 0).animation(duration: slow ? 1 : 0, curve: \"linear\")", state: "state on = false\nstate slow = false")
        try stage.paint(0)
        let immediate = try stage.paint(1, ["on": .bool(true)])
        XCTAssertEqual(immediate.look.opacity, 1)
        XCTAssertNil(immediate.wake)
        XCTAssertEqual(try stage.paint(2, ["on": .bool(false), "slow": .bool(true)]).look.opacity, 1)
        XCTAssertEqual(try stage.paint(2.5).look.opacity, 0.5, accuracy: 1e-9)
    }

    func testOnlyColorsUseTheColorAnimation() throws {
        let stage = try Stage("""
        state on = false
        ZStack(alignment: .topLeading) {
            Rect().fill(on ? "#0000ff" : "#ff0000").frame(width: 40, height: 40).opacity(on ? 1 : 0.5).colorAnimation(duration: 1, curve: "linear").id("box")
        }.fillWidth().fillHeight()
        """)
        try stage.paint(0)
        try stage.paint(1, ["on": .bool(true)])
        let look = try stage.paint(1.5).look
        XCTAssertEqual(look.opacity, 1)
        XCTAssertEqual(look.fill.ink, Ink(0.5, 0, 0.5))
    }

    func testThePaddingOfAPictureMovesWithTheAnimation() throws {
        let stage = try Stage("""
        state on = false
        ZStack(alignment: .topLeading) { Image("face").frame(width: 100, height: 60).padding(on ? 20 : 0).animation(duration: 1, curve: "linear") }.fillWidth().fillHeight()
        """)
        var drawn = CGRect.null
        stage.painter.art = { _, canvas, rect in
            drawn = canvas.t.bounds(rect)
            return true
        }
        stage.draw(0)
        XCTAssertNotNil(stage.draw(1, ["on": .bool(true)]))
        XCTAssertEqual(drawn, CGRect(x: 0, y: 0, width: 100, height: 60))
        stage.draw(1.5)
        XCTAssertEqual(drawn, CGRect(x: 10, y: 10, width: 80, height: 40))
        XCTAssertNil(stage.draw(2))
        XCTAssertEqual(drawn, CGRect(x: 20, y: 20, width: 60, height: 20))
    }

    func testAPillChangesItsCornersDuringTheWholeAnimation() throws {
        let stage = try box(".cornerRadius(on ? 8 : 999).animation(duration: 1, curve: \"linear\")")
        try stage.paint(0)
        XCTAssertEqual(try stage.paint(1, ["on": .bool(true)]).look.radii, Radii(20))
        XCTAssertEqual(try stage.paint(1.5).look.radii, Radii(14))
        XCTAssertEqual(try stage.paint(2).look.radii, Radii(8))
    }

    func testNewAndReturningViewsStartInPlace() throws {
        let stage = try box(".opacity(on ? 1 : 0.5).hidden(gone).animation(duration: 1, curve: \"linear\")", state: "state on = false\nstate gone = false")
        try stage.paint(0)
        stage.draw(1, ["gone": .bool(true)])
        XCTAssertEqual(try stage.paint(2, ["gone": .bool(false), "on": .bool(true)]).look.opacity, 1)
    }

    func testResizingTheWindowDoesNotAnimate() throws {
        let stage = try Stage("ZStack { Rect().fillWidth().fillHeight().animation(duration: 1, curve: \"linear\").id(\"box\") }.fillWidth().fillHeight()")
        try stage.paint(0)
        stage.size = CGSize(width: 300, height: 200)
        let resized = try stage.paint(1)
        XCTAssertEqual(resized.look.frame.width, 300)
        XCTAssertNil(resized.wake)
    }

    func testARecycledRowStartsWithItsOwnLook() throws {
        let stage = try Stage("""
        ScrollView { List(spacing: 0) { for row in range(400) key row {
            ZStack(alignment: row % 2 == 0 ? .leading : .trailing) {
                Rect().fill(row % 2 == 0 ? "#ff0000" : "#0000ff").frame(width: 20, height: 20).animation(duration: 1, curve: "linear")
            }.frame(height: 20).fillWidth().opacity(row % 3 == 0 ? 0.5 : 1).animation(duration: 1, curve: "linear").id("\\(row)")
        } } }.fillWidth().fillHeight().id("scroll")
        """)
        XCTAssertNil(stage.draw(0))
        let scroll = try XCTUnwrap(stage.find("scroll"))
        var names: [ObjectIdentifier: Set<String>] = [:]
        for frame in 1...20 {
            scroll.scrollOffset.y = CGFloat(frame) * 210
            XCTAssertNil(stage.draw(Double(frame) / 60), "\(frame)")
            scroll.forEachDescendant { if $0.kind == .zstack, !$0.style.id.isEmpty { names[ObjectIdentifier($0), default: []].insert($0.style.id) } }
        }
        XCTAssertTrue(names.values.contains { $0.count > 1 })
    }

    func testRowsMovedTogetherWithTheScrollOffsetStayInPlace() throws {
        let stage = try Stage("""
        state lead = 0
        ScrollView { List { Rect().frame(height: 50 + lead).fillWidth()
            Rect().frame(height: 50).fillWidth().animation(duration: 1, curve: "linear").id("box")
            Rect().frame(height: 900).fillWidth() } }.fillWidth().fillHeight().id("scroll")
        """)
        try stage.paint(0)
        try XCTUnwrap(stage.find("scroll")).scrollOffset.y = 40
        try stage.paint(1)
        try XCTUnwrap(stage.find("scroll")).scrollOffset.y = 70
        let carried = try stage.paint(2, ["lead": .int(30)])
        XCTAssertEqual(carried.look.frame.minY, 80)
        XCTAssertNil(carried.wake)
        XCTAssertEqual(try stage.paint(3, ["lead": .int(0)]).look.frame.minY, 80)
        XCTAssertEqual(try stage.paint(3.5).look.frame.minY, 65)
    }

    private func shot(_ modifiers: String, _ steps: [String]) throws -> Data {
        let source = "state on = false\nRect().fill(on ? \"#0000ff\" : \"#ff0000\").frame(width: on ? 80 : 40, height: 40).opacity(on ? 0.5 : 1)\(modifiers).onTap { on = true }"
        let screen = try Screen(document: LoomCompiler.compile(source), title: "", size: CGSize(width: 100, height: 100), state: [:])
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: file) }
        XCTAssertTrue(try Desktop.run(screen, Options(["animation.loom"] + steps + ["--shot", file.path])))
        return try Data(contentsOf: file)
    }

    func testAPictureShowsTheOldStateUntilTheAnimationStarts() throws {
        let click = ["--click", "50,50"], animation = ".animation(duration: 1, curve: \"linear\", delay: 60)"
        let old = try shot("", []), new = try shot("", click)
        XCTAssertNotEqual(old, new)
        XCTAssertEqual(try shot(animation, click), old)
        XCTAssertEqual(try shot(animation, click + ["--wait", "62"]), new)
    }

    func testAPathWithTheSameCommandsMorphs() throws {
        func shape(_ data: String, _ modifiers: String = "") throws -> Screen {
            let source = "state on = false\nstate other = false\nZStack { Path(\(data)).contentMode(\"original\").fill(\"#ff0000\").border(\"#0000ff\", 2).frame(width: 80, height: 80)\(modifiers) }"
            return try Screen(document: LoomCompiler.compile(source), title: "", size: CGSize(width: 100, height: 100), state: [:])
        }
        let low = "\"M0 80 L80 80 L0 40 Z\"", high = "\"M0 0 L80 40 L40 80 Z\"", square = "\"M0 0 L80 0 L80 80 L0 80 Z\""
        let screen = try shape("other ? \(square) : on ? \(high) : \(low)", ".animation(duration: 1, curve: \"linear\")")
        XCTAssertEqual(try screen.picture(at: 0), try shape(low).picture())
        screen.show(["on": .bool(true)])
        XCTAssertEqual(try screen.picture(at: 1), try shape(low).picture())
        XCTAssertEqual(try screen.picture(at: 1.5), try shape("\"M0 40 L80 60 L20 60 Z\"").picture())
        XCTAssertNotNil(screen.painter.wake)
        XCTAssertEqual(try screen.picture(at: 2), try shape(high).picture())
        XCTAssertNil(screen.painter.wake)
        screen.show(["other": .bool(true)])
        XCTAssertEqual(try screen.picture(at: 3), try shape(square).picture())
    }

    func testAPictureShowsTheStrokeOnItsWay() throws {
        func ring(_ end: String, _ modifiers: String = "") throws -> Screen {
            let source = "state on = false\nZStack { Path(\"M0 0 L80 0 L80 80\").stroke(start: 0, end: \(end)).border(\"#ff0000\", 4).frame(width: 80, height: 80)\(modifiers) }"
            return try Screen(document: LoomCompiler.compile(source), title: "", size: CGSize(width: 100, height: 100), state: [:])
        }
        let screen = try ring("on ? 1 : 0", ".animation(duration: 1, curve: \"linear\")")
        XCTAssertEqual(try screen.picture(at: 0), try ring("0").picture())
        screen.show(["on": .bool(true)])
        screen.frame(screen.initialSize, scale: 1, time: 1)
        XCTAssertEqual(try screen.picture(at: 1.5), try ring("0.5").picture())
        XCTAssertEqual(try screen.picture(at: 2), try ring("1").picture())
    }
}
