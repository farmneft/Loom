import AppKit
import XCTest
@testable import LoomCompiler
@testable import LoomCore
@testable import LoomUI

final class UnseenRowDrawingTests: XCTestCase {
    private static let source = """
    state chats = []
    ScrollView {
        List(spacing: 0) {
            for c in chats key c.id {
                HStack(spacing: 10) {
                    Rect().frame(width: 50, height: 50)
                    VStack(spacing: 3, alignment: .leading) {
                        HStack { Text(c.title).lineLimit(1); Spacer(); Text("12:00") }
                        HStack(spacing: 6, alignment: .top) {
                            Text(c.text).lineLimit(2).id("preview\\(c.id)")
                            Spacer()
                            if c.unread > 0 { Text("\\(c.unread)").padding(h: 5).background(.accent) }
                        }.frame(height: 34)
                    }.grow()
                }.padding(h: 10, v: 9).frame(height: 76).fillWidth()
            }
        }
    }.fillWidth().fillHeight()
    """

    private func makeView(rows: Int = 200) throws -> LoomView {
        let chats = (0..<rows).map { index in
            Value.record(["id": .int(index), "title": .string("Chat \(index)"), "text": .string("Preview \(index)"), "unread": .int(0)])
        }
        let document = try Document(data: LoomCompiler.compile(Self.source).encoded())
        let view = LoomView(document: document, initialState: ["chats": .list(chats)], frame: NSRect(x: 0, y: 0, width: 420, height: 760))
        view.updateNow()
        settle(view)
        return view
    }

    private func settle(_ view: LoomView) {
        for _ in 0..<30 {
            view.waitForBackgroundWork()
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.002))
        }
    }

    private func patch(_ view: LoomView, _ index: Int, _ fields: [String: Value]) {
        _ = view.runtime.applyListOps("chats", [.patch(key: .int(index), fields: fields, at: index)])
        view.updateNow()
    }

    private func row(_ view: LoomView, _ index: Int) throws -> Element {
        try XCTUnwrap(view.runtime.lazyForEaches[0].lazyRows?[index])
    }

    private func preview(_ view: LoomView, _ index: Int) throws -> Element {
        try XCTUnwrap(view.element(id: "preview\(index)"))
    }

    private let long = "A much longer preview that certainly needs a second line because it does not fit beside the badge"

    func testARowOutsideTheViewWaitsUntilItComesNear() throws {
        let view = try makeView()
        let scroll = try XCTUnwrap(view.firstScroll())
        for index in [14, 24] {
            let shaped = view.textSystem.layouts
            for step in 0..<5 { patch(view, index, ["text": .string(long + " \(step)"), "unread": .int(step + 1)]) }
            XCTAssertEqual(view.textSystem.layouts, shaped, "row \(index) was shaped while it could not be seen")
            XCTAssertTrue(try row(view, index).holdsRowLayout)
        }
        view.scroll(scroll, by: 76 * 20)
        for index in [14, 24] {
            let row = try row(view, index)
            XCTAssertFalse(row.holdsRowLayout)
            XCTAssertFalse(row.touched)
            let text = try preview(view, index)
            XCTAssertEqual((text.textLayout as? TextBox).map { $0.string as String }, long + " 4")
        }
        let eager = try makeView()
        for index in [14, 24] { patch(eager, index, ["text": .string(long + " 4"), "unread": .int(5)]) }
        eager.scroll(try XCTUnwrap(eager.firstScroll()), by: 76 * 20)
        for index in [14, 24] {
            var frames: [[CGRect]] = [[], []]
            for (side, view) in [view, eager].enumerated() { try row(view, index).forEachDescendant { frames[side].append($0.frame) } }
            XCTAssertEqual(frames[0], frames[1])
        }
    }

    func testAChangeRightBeforeAScrollIsDrawnInTheSameFrame() throws {
        let view = try makeView()
        let scroll = try XCTUnwrap(view.firstScroll())
        patch(view, 14, ["text": .string(long)])
        view.scroll(scroll, by: 150)
        view.scroll(scroll, by: 150)
        XCTAssertFalse(try row(view, 14).holdsRowLayout)
        XCTAssertFalse(try row(view, 14).touched)
        XCTAssertEqual((try preview(view, 14).textLayout as? TextBox).map { $0.string as String }, long)
    }

    func testAFrameInsideAWaitingRowIsCurrent() throws {
        let view = try makeView(), eager = try makeView()
        patch(view, 14, ["text": .string(long)])
        XCTAssertTrue(try row(view, 14).holdsRowLayout)
        eager.scroll(try XCTUnwrap(eager.firstScroll()), by: 76 * 10)
        patch(eager, 14, ["text": .string(long)])
        eager.scroll(try XCTUnwrap(eager.firstScroll()), by: -76 * 10)
        XCTAssertEqual(view.absoluteFrame(try preview(view, 14)), eager.absoluteFrame(try preview(eager, 14)))
    }

    func testRenderedTextIncludesWaitingRows() throws {
        let view = try makeView()
        patch(view, 13, ["text": .string("needle")])
        XCTAssertTrue(try row(view, 13).holdsRowLayout)
        XCTAssertFalse(view.renderedTextSnapshot().matches("needle").isEmpty)
        XCTAssertFalse(try row(view, 13).holdsRowLayout)
    }

    func testAResizeLaysOutWaitingRows() throws {
        let view = try makeView(), eager = try makeView()
        patch(view, 24, ["text": .string(long)])
        for side in [view, eager] {
            side.setFrameSize(NSSize(width: 300, height: 760))
            side.updateNow()
        }
        patch(eager, 24, ["text": .string(long)])
        for side in [view, eager] { side.scroll(try XCTUnwrap(side.firstScroll()), by: 76 * 18) }
        XCTAssertEqual(try preview(view, 24).frame, try preview(eager, 24).frame)
    }

    func testPrefetchedRowsAreShapedInParallelLikeSerialOnes() throws {
        let view = try makeView()
        let scroll = try XCTUnwrap(view.firstScroll())
        view.prewarmsListText = false
        view.scroll(scroll, by: 76 * 60)
        settle(view)
        var parallel: [CGRect] = [], serial: [CGRect] = []
        let rows = view.runtime.lazyForEaches[0].children
        for row in rows { row.forEachDescendant { parallel.append($0.frame) } }
        view.runtime.root.invalidateSubtreeLayout()
        view.layoutEngine.layout(view.runtime.root, in: view.bounds.size)
        for row in rows { row.forEachDescendant { serial.append($0.frame) } }
        XCTAssertEqual(parallel, serial)
    }
}
