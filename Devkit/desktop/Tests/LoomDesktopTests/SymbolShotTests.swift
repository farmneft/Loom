@testable import LoomDesktop
import LoomCompiler
import XCTest

final class SymbolShotTests: XCTestCase {
    private func shot(_ body: String) throws -> Data {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let page = folder.appendingPathComponent("page.loom"), shot = folder.appendingPathComponent("shot.png")
        try "ZStack { \(body) }.fillWidth().fillHeight()".write(to: page, atomically: true, encoding: .utf8)
        try "<svg xmlns='http://www.w3.org/2000/svg' width='16' height='16' viewBox='0 0 16 16'><rect x='2' y='6' width='12' height='9' fill='#123456'/></svg>"
            .write(to: folder.appendingPathComponent("lock.svg"), atomically: true, encoding: .utf8)
        let options = try Options([page.path, "--icons", folder.path, "--size", "40x40", "--shot", shot.path])
        XCTAssertTrue(try Desktop.run(try Screen(options), options))
        return try Data(contentsOf: shot)
    }

    func testAMissingSymbolDrawsItsFallbackInItsColor() throws {
        let frame = ".frame(width: 16, height: 16)"
        let red = try shot("Image(\"lock\").tint(.red)\(frame)")
        XCTAssertEqual(try shot("Image(\"lock.shield.fill\").symbol(size: 14, fallback: \"lock\").color(.red)\(frame)"), red)
        XCTAssertEqual(try shot("Image(\"lock.shield.fill\").symbol(fallback: \"lock\").color(.blue).tint(.red)\(frame)"), red)
        XCTAssertNotEqual(try shot("Image(\"lock.shield.fill\")\(frame)"), red)
    }

    func testAMissingSymbolWithoutAFallbackDrawsNothing() throws {
        let empty = try shot("Spacer().frame(width: 16, height: 16)")
        XCTAssertEqual(try shot("Image(\"lock.shield.fill\").symbol(size: 14).frame(width: 16, height: 16)"), empty)
        XCTAssertNotEqual(try shot("Image(\"lock\").symbol(size: 14).frame(width: 16, height: 16)"), empty)
    }
}
