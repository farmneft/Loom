import XCTest
@testable import LoomCompiler
@testable import LoomCore

final class UnseenRowTests: XCTestCase {
    typealias Fuzz = RelayoutFuzzTests

    private static let source = """
    state chats = []
    state big = false
    state wide = 0
    VStack(spacing: 0) {
        Text("header").frame(height: 30)
        ScrollView {
            List(spacing: 1) {
                for c in chats key c.id {
                    if c.tall {
                        VStack(alignment: .leading) { Text(c.text); Text(c.title) }.padding(6)
                    } else {
                        HStack(spacing: 8) {
                            Rect().frame(width: 40, height: 40)
                            VStack(spacing: 2, alignment: .leading) {
                                HStack(spacing: 4) { Text(c.title).lineLimit(1); if c.online { Rect().frame(width: 8, height: 8) }; Spacer(); Text("12:00") }
                                HStack(spacing: 6, alignment: .top) {
                                    if c.typing != "" { HStack(spacing: 5) { Rect().frame(width: 12, height: 6); Text(c.typing).lineLimit(1) } } else { Text(c.text).font(size: big ? 15 : 13).lineLimit(2) }
                                    Spacer()
                                    if c.unread > 0 { Text("\\(c.unread)").padding(h: 5).frame(minWidth: 20, height: 20) }
                                }.frame(height: 34)
                            }.grow()
                        }.padding(h: 10 + wide).frame(height: 70).fillWidth()
                    }
                }
            }
        }.grow().id("chats")
    }
    """

    private static func words(_ gen: inout Fuzz.Generator, _ limit: Int) -> String {
        (0..<(1 + gen.next(limit))).map { _ in String(repeating: "w", count: 1 + gen.next(9)) }.joined(separator: " ")
    }

    private static func chat(_ id: Int, tall: Bool = false, _ gen: inout Fuzz.Generator) -> Value {
        .record(["id": .int(id), "title": .string(words(&gen, 4)), "text": .string(words(&gen, 14)), "typing": .string(""),
                 "online": .bool(gen.next(2) == 0), "unread": .int(gen.next(3) == 0 ? gen.next(2000) : 0), "tall": .bool(tall)])
    }

    private final class Side {
        let runtime: LoomRuntime
        let measurer = Fuzz.Measurer()
        let engine: LayoutEngine
        var size = CGSize(width: 320, height: 400)
        var margins: (redrawn: CGFloat, created: CGFloat) = (40, 150)
        let holds: Bool

        init(_ source: String = UnseenRowTests.source, state: [String: Value], holds: Bool) throws {
            self.holds = holds
            runtime = LoomRuntime(document: try LoomCompiler.compile(source), initialState: state, lazy: true, trust: .app)
            engine = LayoutEngine(measurer: measurer)
            layout()
            realize(0..<40)
            draw()
            if holds { hold() }
        }

        var rows: Element { runtime.lazyForEaches[0] }
        var scroll: Element {
            var node = rows
            while let parent = node.layoutParent, node.kind != .scroll { node = parent }
            return node
        }

        func hold() {
            engine.seenRows = { [unowned self] scroll in
                let y = scroll.scrollOffset.y, height = scroll.frame.height
                return LoomRowReach(redrawn: (y - margins.redrawn)...(y + height + margins.redrawn), created: (y - margins.created)...(y + height + margins.created))
            }
        }

        func layout() {
            _ = runtime.flush()
            engine.layout(runtime.root, in: size)
            runtime.endInsertions()
        }

        func realize(_ range: Range<Int>) {
            for index in range where index < rows.rowCount { runtime.realize(rows, row: index) }
            layout()
        }

        func near(_ row: Element, _ margin: CGFloat) -> Bool {
            guard let index = row.locals.last?.asInt, rows.rowOffsets.indices.contains(index) else { return false }
            let top = rows.rowOffsets[index], bottom = top + rows.rowHeightList[index]
            return bottom >= scroll.scrollOffset.y - margin && top <= scroll.scrollOffset.y + scroll.frame.height + margin
        }

        func draw() {
            func clean(_ e: Element) {
                e.dirty = []
                e.touched = false
                e.rendered = true
                for c in e.children { clean(c) }
            }
            for row in rows.children {
                if near(row, margins.created) {
                    if !row.holdsRowLayout { clean(row) }
                } else {
                    row.forEachDescendant { $0.rendered = false }
                }
            }
            var node: Element? = rows
            while let e = node {
                e.touched = false
                e.dirty = []
                node = e.parent
            }
        }

        func shot(all: Bool) -> Fuzz.Shot {
            var shot = Fuzz.Shot()
            shot.frames = [scroll.frame, rows.layoutParent?.frame ?? .zero]
            shot.content = [scroll.contentSize]
            for (offset, height) in zip(rows.rowOffsets, rows.rowHeightList) { shot.content.append(CGSize(width: offset, height: height)) }
            for row in rows.children.sorted(by: { ($0.locals.last?.asInt ?? 0) < ($1.locals.last?.asInt ?? 0) }) where all || near(row, margins.redrawn) {
                Fuzz.shot(row, &shot, measurer)
            }
            return shot
        }
    }

    private static func chats(_ count: Int, tallEvery: Int = 0) -> Value {
        var gen = Fuzz.Generator(state: 5)
        return .list((0..<count).map { chat($0, tall: tallEvery > 0 && $0 % tallEvery == 0, &gen) })
    }

    private func patch(_ side: Side, _ index: Int, _ fields: [String: Value]) {
        _ = side.runtime.applyListOps("chats", [.patch(key: .int(index), fields: fields, at: index)])
    }

    private static func fuzz(_ seed: UInt64, saved: inout Int) throws -> String? {
        var gen = Fuzz.Generator(state: 0x51ed_270b_0000_0001 &+ seed &* 0x2545_f491_4f6c_dd1d)
        let state: [String: Value] = ["chats": chats(60, tallEvery: seed % 3 == 0 ? 7 : 0)]
        let live = try Side(state: state, holds: true), eager = try Side(state: state, holds: false)
        var next = 1000
        var keys = Array(0..<60)
        for step in 0..<80 {
            switch gen.next(16) {
            case 0:
                let width = gen.pick([240.0, 320, 401.5])
                for side in [live, eager] { side.size.width = width }
            case 1:
                let big = Value.bool(gen.next(2) == 0)
                for side in [live, eager] { side.runtime.set("big", big) }
            case 2:
                let wide = Value.int(gen.next(30))
                for side in [live, eager] { side.runtime.set("wide", wide) }
            case 3:
                let at = gen.next(keys.count)
                let item = chat(next, tall: gen.next(4) == 0, &gen)
                keys.insert(next, at: at)
                next += 1
                for side in [live, eager] { _ = side.runtime.applyListOps("chats", [.insert(at: at, record: item)]) }
            case 4:
                let at = gen.next(keys.count)
                let key = keys.remove(at: at)
                for side in [live, eager] { _ = side.runtime.applyListOps("chats", [.remove(key: .int(key), at: at)]) }
            case 5, 6, 7:
                let y = min(max(0, live.scroll.scrollOffset.y + CGFloat(gen.next(900)) - 450), live.scroll.maxScrollOffset)
                for side in [live, eager] { side.scroll.scrollOffset.y = y }
            default:
                for _ in 0..<(1 + gen.next(6)) {
                    let at = gen.next(min(40, keys.count))
                    let fields: [String: Value]
                    switch gen.next(5) {
                    case 0: fields = ["typing": .string(gen.next(2) == 0 ? words(&gen, 3) : "")]
                    case 1: fields = ["online": .bool(gen.next(2) == 0)]
                    case 2: fields = ["unread": .int(gen.next(2) == 0 ? gen.next(3000) : 0)]
                    case 3: fields = ["title": .string(words(&gen, 5))]
                    default: fields = ["text": .string(words(&gen, 16)), "typing": .string("")]
                    }
                    for side in [live, eager] { _ = side.runtime.applyListOps("chats", [.patch(key: .int(keys[at]), fields: fields, at: at)]) }
                }
            }
            for side in [live, eager] {
                side.layout()
                side.realize(0..<40)
                side.draw()
            }
            let a = live.shot(all: false), b = eager.shot(all: false)
            guard a == b else { return "seed \(seed) step \(step): \(LayoutWorkFuzzTests.firstDifference(a, b))" }
        }
        saved += eager.measurer.calls - live.measurer.calls
        live.engine.seenRows = nil
        live.layout()
        eager.layout()
        let a = live.shot(all: true), b = eager.shot(all: true)
        guard a == b, live.runtime.root.heldRows.isEmpty else { return "seed \(seed) end: \(LayoutWorkFuzzTests.firstDifference(a, b))" }
        return nil
    }

    func testHoldingUnseenRowsNeverChangesASeenRow() throws {
        let seeds = Int(ProcessInfo.processInfo.environment["UNSEEN_ROW_FUZZ_SEEDS"] ?? "") ?? 60
        var saved = 0
        var failures: [String] = []
        for seed in 0..<UInt64(seeds) {
            if let failure = try Self.fuzz(seed, saved: &saved) { failures.append(failure) }
        }
        XCTAssertEqual(failures.count, 0, failures.prefix(3).joined(separator: "\n"))
        XCTAssertGreaterThan(saved, 0)
    }

    func testAnUnseenRowThatChangesOftenIsMeasuredOnceWhenItComesNear() throws {
        let side = try Side(state: ["chats": Self.chats(60)], holds: true)
        let calls = side.measurer.calls, places = side.engine.placeCount
        for step in 0..<20 {
            patch(side, 30, ["text": .string("changed \(step) with enough words to need a second line of text")])
            side.layout()
            side.draw()
        }
        XCTAssertEqual(side.measurer.calls, calls)
        XCTAssertLessThan(side.engine.placeCount - places, 40)
        XCTAssertFalse(side.engine.awaitsSeenRows(side.runtime.root))
        side.scroll.scrollOffset.y = 30 * 71 - 200
        XCTAssertTrue(side.engine.awaitsSeenRows(side.runtime.root))
        side.layout()
        XCTAssertGreaterThan(side.measurer.calls, calls)
        XCTAssertLessThan(side.measurer.calls - calls, 8)
        XCTAssertTrue(side.engine.takeReleasedRows())
        XCTAssertTrue(side.runtime.root.heldRows.isEmpty)
        let eager = try Side(state: ["chats": Self.chats(60)], holds: false)
        patch(eager, 30, ["text": .string("changed 19 with enough words to need a second line of text")])
        eager.scroll.scrollOffset.y = 30 * 71 - 200
        eager.layout()
        XCTAssertEqual(side.shot(all: true), eager.shot(all: true))
    }

    func testASeenRowIsLaidOutAtOnce() throws {
        let side = try Side(state: ["chats": Self.chats(60)], holds: true)
        let calls = side.measurer.calls
        patch(side, 2, ["text": .string("another preview")])
        side.layout()
        XCTAssertGreaterThan(side.measurer.calls, calls)
        XCTAssertTrue(side.runtime.root.heldRows.isEmpty)
    }

    func testARowWhoseHeightFollowsItsTextIsLaidOutAtOnce() throws {
        let side = try Side(state: ["chats": Self.chats(60, tallEvery: 5)], holds: true)
        let before = side.rows.totalHeight
        patch(side, 30, ["text": .string(String(repeating: "several words ", count: 30))])
        side.layout()
        XCTAssertGreaterThan(side.rows.totalHeight, before)
        XCTAssertTrue(side.runtime.root.heldRows.isEmpty)
    }

    func testAskingForAFrameInsideAnUnseenRowLaysItOut() throws {
        let side = try Side(state: ["chats": Self.chats(60)], holds: true)
        patch(side, 30, ["title": .string("a")])
        patch(side, 31, ["title": .string("b")])
        side.layout()
        let row = try XCTUnwrap(side.rows.lazyRows?[30])
        XCTAssertTrue(row.holdsRowLayout)
        var title: Element?
        row.forEachDescendant { if title == nil, $0.kind == .text { title = $0 } }
        let text = try XCTUnwrap(title)
        side.engine.layOutHeldRow(of: text) { side.layout() }
        XCTAssertEqual(text.frame.width, Fuzz.Measurer.measure(text, .infinity).width)
        XCTAssertFalse(row.holdsRowLayout)
        XCTAssertEqual(side.rows.lazyRows?[31]?.holdsRowLayout, true)
    }

    func testRemovedRowsDoNotStayHeld() throws {
        let side = try Side(state: ["chats": Self.chats(60)], holds: true)
        weak var row: Element?
        try autoreleasepool {
            patch(side, 30, ["title": .string("a")])
            side.layout()
            row = try XCTUnwrap(side.rows.lazyRows?[30])
            side.runtime.set("chats", .list([]))
            side.layout()
        }
        XCTAssertTrue(side.runtime.root.heldRows.isEmpty)
        XCTAssertFalse(row?.holdsRowLayout ?? false)
    }

    func testReleasedRowsAreTouchedUpToTheRoot() throws {
        let side = try Side(state: ["chats": Self.chats(60)], holds: true)
        side.margins = (0, 2000)
        side.draw()
        patch(side, 20, ["title": .string("a")])
        side.layout()
        side.draw()
        let row = try XCTUnwrap(side.rows.lazyRows?[20])
        XCTAssertTrue(row.touched)
        XCTAssertFalse(side.rows.touched)
        side.scroll.scrollOffset.y = 20 * 71 - 100
        side.layout()
        var node: Element? = row
        while let e = node {
            XCTAssertTrue(e.touched)
            node = e.parent
        }
    }
}
