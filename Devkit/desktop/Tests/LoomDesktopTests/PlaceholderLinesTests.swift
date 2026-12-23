@testable import LoomDesktop
import LoomCompiler
import LoomCore
import XCTest

final class PlaceholderLinesTests: XCTestCase {
    private func heights(_ steps: String...) throws -> [CGFloat] {
        let screen = try Screen(document: LoomCompiler.compile("""
        state text = ""
        VStack(spacing: 0) {
            for lines in [1, 0, 2] key lines {
                TextField("Tell the assistant how it should answer, for example briefly and with a joke", text: $text).placeholderLines(lines).id(str(lines))
            }
            TextField("Short", text: $text).placeholderLines(0).id("short")
            TextField("Tell the assistant how it should answer, for example briefly and with a joke", text: $text).placeholderLines(0).lineLimit(2).id("growing")
        }.frame(width: 180)
        """), title: "", size: CGSize(width: 180, height: 400), state: [:])
        let shot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: shot) }
        XCTAssertTrue(try Desktop.run(screen, Options(["fields.loom"] + steps + ["--shot", shot.path])))
        var heights: [CGFloat] = []
        screen.change(0) { $0.root.forEachDescendant { if $0.kind == .textField { heights.append($0.frame.height) } } }
        return heights
    }

    func testAFieldKeepsTheHeightOfItsWrappedPlaceholder() throws {
        let empty = try heights()
        XCTAssertEqual(empty[0], 28)
        XCTAssertGreaterThan(empty[2], 28)
        XCTAssertGreaterThan(empty[1], empty[2])
        XCTAssertEqual(empty[3], 28)
        XCTAssertEqual(empty[4], empty[1])
        XCTAssertEqual(try heights("--click", "60,10", "--type", "Hi"), empty)
    }

    func testTheTextStartsInTheFirstLineOfThePlaceholder() throws {
        let screen = try Screen(document: LoomCompiler.compile("""
        state text = "Hi"
        VStack { TextField("Tell the assistant how it should answer, for example briefly", text: $text).placeholderLines(0) }.frame(width: 180)
        """), title: "", size: CGSize(width: 180, height: 200), state: [:])
        let shot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: shot) }
        var tops: [Double] = [], lines: [Int] = []
        for text in ["Hi", ""] {
            screen.show(["text": .string(text)])
            XCTAssertTrue(try Desktop.run(screen, Options(["field.loom", "--shot", shot.path])))
            var field: Element?
            screen.change(0) { $0.root.forEachDescendant { if $0.kind == .textField { field = $0 } } }
            let layout = FieldLayout(try XCTUnwrap(field), screen.type, field: nil, texts: screen.painter.texts)
            tops.append(layout.caret(0).minY.native)
            lines.append(layout.block.lines)
        }
        XCTAssertEqual(lines[0], 1)
        XCTAssertGreaterThan(lines[1], 1)
        XCTAssertEqual(tops[0], tops[1])
        XCTAssertLessThan(tops[0], 10)
    }
}
