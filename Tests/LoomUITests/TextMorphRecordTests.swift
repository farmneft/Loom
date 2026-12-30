#if DEBUG || LOOM_TEST_CLOCK
import AppKit
import XCTest
@testable import LoomCompiler
@testable import LoomCore
@testable import LoomCoreAnimationCA
@_spi(LoomBench) @testable import LoomUI

/// What the Mac shows while a text changes, written down before the drawing moves to Rust: every layer under the text at six
/// moments of the change, its place, opacity, scale, part of the picture, blur and mask. The lines start with `MORPH `; with
/// `LOOM_MORPH_RECORD` set to a folder they are also written there.
final class TextMorphRecordTests: XCTestCase {
    private var lines: [String] = []

    override func setUp() {
        super.setUp()
        TextLayer.reducesMotion = { false }
    }

    override func tearDown() {
        TextLayer.reducesMotion = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        super.tearDown()
    }

    private func number(_ value: CGFloat) -> String {
        let text = String(format: "%.2f", Double(value))
        return text == "-0.00" ? "0.00" : text
    }

    private func box(_ rect: CGRect) -> String {
        [rect.minX, rect.minY, rect.width, rect.height].map(number).joined(separator: ",")
    }

    private func describe(_ layer: CALayer, _ path: String, into label: String) {
        var line = "MORPH \(label) \(path) at=\(number(layer.position.x)),\(number(layer.position.y)) size=\(number(layer.bounds.width))x\(number(layer.bounds.height))"
        line += " opacity=\(number(CGFloat(layer.opacity))) scale=\(number(layer.transform.m11))"
        if layer.contents != nil { line += " part=\(box(layer.contentsRect))" }
        if !(layer.filters ?? []).isEmpty { line += " blur=\(number(LoomBlur.radius(layer)))" }
        if let color = layer.backgroundColor, color.alpha > 0 { line += " fill=\(number(color.alpha))" }
        if let mask = layer.mask { line += " mask=\(box(mask.frame))" }
        lines.append(line)
        for (index, sublayer) in (layer.sublayers ?? []).enumerated() { describe(sublayer, "\(path).\(index)", into: label) }
    }

    /// Changes `t` from `old` to `new` under a clock that the test moves, and describes the layers at six moments. `later` changes
    /// the text a second time when `at` seconds of the first change have passed; the moments are then counted from there.
    @MainActor private func record(_ name: String, from old: String, to new: String, width: Int = 220, transition: String = "textMorph",
                        later: (at: Double, text: String)? = nil) throws {
        let source = """
        state t = ""
        ZStack(alignment: .topLeading) {
            Text(t).font(size: 13).frame(width: \(width)).animation(duration: 0.4, curve: "linear").contentTransition("\(transition)").id("t")
        }
        """
        let document = try Document(data: LoomCompiler.compile(source).encoded())
        let view = LoomView(document: document, initialState: ["t": .string(old)], frame: CGRect(x: 0, y: 0, width: 300, height: 120),
                            trust: .app, rendersInitially: false)
        let clock = try XCTUnwrap(LoomTestAnimationClock(view: view, framesPerSecond: 60))
        let window = makeWindow(view)
        defer { window.close() }
        func advance(to frame: Int) {
            while clock.frame < frame { clock.advance() }
            _ = clock.picture()
        }
        advance(to: 30)
        let text = try PageText(view)
        view.runtime.set("t", .string(new))
        view.updateNow()
        _ = clock.picture()
        if let later {
            advance(to: clock.frame + Int((later.at * 60).rounded()))
            view.runtime.set("t", .string(later.text))
            view.updateNow()
            _ = clock.picture()
        }
        let start = clock.frame, total = text.morph?.total ?? 0.4
        let element = try XCTUnwrap(view.element(id: "t"))
        let counts: [Int] = view.textMorph(element).map { [$0.moved, $0.removed, $0.inserted, $0.lines] } ?? []
        lines.append("MORPH \(name) total=\(number(CGFloat(total))) morphs=\(text.morph != nil) counts=\(counts)")
        for part in [0, 0.1, 0.25, 0.5, 0.75, 1.1] {
            advance(to: start + Int((part * total * 60).rounded()))
            let copy = try XCTUnwrap(LoomLayerCopy(text.layer, presentation: true), name).make()
            describe(copy, "0", into: "\(name) t=\(String(format: "%.2f", part))")
        }
    }

    @MainActor func testRecordWhatTheMacShows() throws {
        try record("insert", from: "Hello world", to: "Hello brave world")
        try record("delete", from: "Hello brave world", to: "Hello world")
        try record("replace", from: "See you at five", to: "See you at six")
        try record("wrap", from: "one two three", to: "one two three four five six seven", width: 120)
        try record("emoji", from: "Score 😀 10", to: "Score 😃 11")
        try record("rightToLeft", from: "שלום עולם", to: "שלום לכולם")
        try record("interrupted", from: "Alpha beta", to: "Alpha delta", later: (at: 0.15, text: "Omega delta"))
        try record("stream", from: "The answer is", to: "The answer is forty two", transition: "stream")
        for line in lines { print(line) }
        if let folder = ProcessInfo.processInfo.environment["LOOM_MORPH_RECORD"].map({ URL(fileURLWithPath: $0) }) {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try lines.joined(separator: "\n").write(to: folder.appendingPathComponent("text-morph.txt"), atomically: true, encoding: .utf8)
        }
        XCTAssertTrue(lines.contains { $0.hasPrefix("MORPH insert ") && $0.contains("morphs=true") }, "the record holds a morph")
        XCTAssertGreaterThan(lines.count, 200)
    }
}
#endif
