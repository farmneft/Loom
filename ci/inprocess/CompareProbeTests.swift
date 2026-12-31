import XCTest
import Foundation
import LoomCore
@_spi(LoomDesktop) @testable import LoomTools
import LoomUI

/// Every test file run by the Swift runner (`test`) or by the Rust runner in this process (`runnerTest`).
final class CompareProbeTests: XCTestCase {
    func testRunEveryFile() throws {
        let environment = ProcessInfo.processInfo.environment
        let side = environment["CMP_SIDE"]!
        let root = URL(fileURLWithPath: environment["CMP_ROOT"]!), list = environment["CMP_LIST"]!, out = environment["CMP_OUT"]!
        var tooling = LoomHostProfile.current.tooling
        (tooling.stringsPath, tooling.themeDirectory) = ("Telegram-Mac/en.lproj/Localizable.strings", "tools/loom/theme")
        let profile = try LoomHostProfileFile.load(URL(fileURLWithPath: environment["CMP_PROF"]!)).with(tooling: tooling)
        LoomHostProfile.current = profile
        for module in try FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: "\(environment["CMP_PROF"]!)/modules"), includingPropertiesForKeys: nil)
            where module.pathExtension == "loom" && !module.lastPathComponent.hasSuffix(".test.loom") {
            LoomHostModules.register("telegram:" + module.deletingPathExtension().lastPathComponent, text: try String(contentsOf: module, encoding: .utf8))
        }
        let files = try String(contentsOfFile: list, encoding: .utf8).split(separator: "\n").map(String.init)
        if !FileManager.default.fileExists(atPath: out) { FileManager.default.createFile(atPath: out, contents: nil) }
        let done = Set(try String(contentsOfFile: out, encoding: .utf8).split(separator: "\n").map { String($0.split(separator: "\t")[0]) })
        let handle = try XCTUnwrap(FileHandle(forWritingAtPath: out))
        handle.seekToEndOfFile()
        for file in files where !done.contains(file) {
            handle.write(Data("\(file)\t#start\t\t\n".utf8))
            var lines = ""
            autoreleasepool {
                do {
                    let tools = LoomDeveloperTools(root: root, profile: profile, trust: .app)
                    let fixture = root.appendingPathComponent(file)
                    let report: LoomTestReport
                    if side == "rust" {
                        let screen = LoomTestReport.fixtureScreen(for: fixture)
                        report = try tools.runnerTest(fixture: fixture, source: String(contentsOf: screen, encoding: .utf8),
                                                      registry: tools.fixtureRegistry(for: screen))
                    } else {
                        report = try tools.test(fixture)
                    }
                    for test in report.tests {
                        let error = (test.error ?? "").replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\t", with: " ")
                        lines += "\(file)\t\(test.name)\t\(test.passed ? "pass" : "fail")\t\(error)\n"
                    }
                } catch {
                    lines += "\(file)\t#file\tfail\t\(String(describing: error).replacingOccurrences(of: "\n", with: " "))\n"
                }
            }
            handle.write(Data(lines.utf8))
        }
    }
}
