import XCTest
@testable import LoomCore

final class SecretTextsTests: XCTestCase {
    func testAFormatSurroundsTheTextOfTheHost() {
        var texts = LoomSecretTexts()
        XCTAssertNil(texts.text(for: "word", format: "1. %@"))
        XCTAssertTrue(texts.set("abandon", for: "word"))
        XCTAssertFalse(texts.set("abandon", for: "word"))
        XCTAssertFalse(texts.set("abandon", for: ""))
        XCTAssertEqual(texts.text(for: "word", format: ""), "abandon")
        XCTAssertEqual(texts.text(for: "word", format: "1. %@ of %@"), "1. abandon of %@")
        XCTAssertTrue(texts.set(nil, for: "word"))
        XCTAssertNil(texts["word"])
    }
}
