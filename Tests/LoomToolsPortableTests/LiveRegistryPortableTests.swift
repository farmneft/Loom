import Foundation
import XCTest
import LoomCore
import LoomTools

final class LiveRegistryPortableTests: XCTestCase {
    func testConfiguredCorePreludeIsNotIndexedAsScreen() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("loom-live-prelude-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("packages/Demo/Sources/Demo")
        let resources = source.appendingPathComponent("Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try Data("component Core() { Text(\"core\") }".utf8).write(to: resources.appendingPathComponent("prelude.loom"))
        try Data("Text(\"screen\")".utf8).write(to: source.appendingPathComponent("screen.loom"))

        let registry = LoomLiveRegistry(root: root, prelude: "component Core() { Text(\"core\") }",
                                        preludePath: "packages/Demo/Sources/Demo/Resources/prelude.loom",
                                        libraries: .standard,
                                        tooling: LoomHostTooling(sourceDirectories: ["packages"]))
        let ready = expectation(description: "live source index")
        DispatchQueue.global().async {
            for _ in 0..<200 {
                if registry.sourceURL(for: "screen") != nil {
                    ready.fulfill()
                    return
                }
                usleep(10_000)
            }
        }
        wait(for: [ready], timeout: 5)
        XCTAssertNotNil(registry.sourceURL(for: "screen"))
        XCTAssertNil(registry.sourceURL(for: "prelude"))
    }
}

