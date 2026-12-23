@testable import LoomDesktop
import LoomCompiler
import LoomCore
import XCTest

final class SecretTextTests: XCTestCase {
    private func open(_ text: String) throws -> Screen {
        try Screen(document: LoomCompiler.compile("VStack { \(text).font(size: 20) }"), title: "", size: CGSize(width: 200, height: 60), state: [:])
    }

    private func shot(_ screen: Screen) throws -> Data {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: file) }
        XCTAssertTrue(try Desktop.run(screen, Options(["secret.loom", "--shot", file.path])))
        return try Data(contentsOf: file)
    }

    func testTheTextOfTheHostIsDrawnInPlaceOfTheOwnOne() throws {
        let blank = try shot(open("Text(\"\")")), word = try open("Text(\"own\").secretText(\"phrase.0\")")
        XCTAssertEqual(try shot(word), blank)
        word.setSecretText("abandon", for: "phrase.0")
        XCTAssertEqual(try shot(word), try shot(open("Text(\"abandon\")")))
        word.setSecretText("zoo", for: "phrase.0")
        word.setSecretText("other", for: "phrase.1")
        XCTAssertEqual(try shot(word), try shot(open("Text(\"zoo\")")))
        word.setSecretText(nil, for: "phrase.0")
        XCTAssertEqual(try shot(word), blank)
        let numbered = try open("Text(\"\").secretText(\"phrase.0\", format: \"1. %@!\")")
        XCTAssertEqual(try shot(numbered), blank)
        numbered.setSecretText("abandon", for: "phrase.0")
        XCTAssertEqual(try shot(numbered), try shot(open("Text(\"1. abandon!\")")))
    }

    func testOnlyTheScreenAndItsReaderKnowTheText() throws {
        let screen = try open("Text(\"\").secretText(\"phrase.0\")")
        screen.setSecretText("abandon", for: "phrase.0")
        _ = try shot(screen)
        XCTAssertEqual(screen.accessNodes().map(\.label), ["abandon"])
        screen.change(0) { $0.root.forEachDescendant { XCTAssertEqual($0.style.text, "") } }
    }

    func testAMockFileHoldsTheTexts() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let page = folder.appendingPathComponent("page.loom"), mock = folder.appendingPathComponent("page.mock.json")
        try "Text(\"\").secretText(\"phrase.0\")".write(to: page, atomically: true, encoding: .utf8)
        try "{\"secrets\": {\"phrase.0\": \"abandon\"}}".write(to: mock, atomically: true, encoding: .utf8)
        let screen = try Screen(Options([page.path, "--mock", mock.path]))
        XCTAssertEqual(screen.type.secret(screen.runtime.root), "abandon")
    }
}
