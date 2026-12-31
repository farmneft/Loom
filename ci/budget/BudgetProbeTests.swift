import XCTest
import Foundation
import LoomCompiler
import LoomCore
@_spi(LoomDesktop) @testable import LoomTools
import LoomUI

/// What every document of the app costs, measured by the Swift budget or by the Rust runner.
final class BudgetProbeTests: XCTestCase {
    func testMeasureEveryDocument() throws {
        let environment = ProcessInfo.processInfo.environment
        let side = environment["BUDGET_SIDE"]!
        let root = URL(fileURLWithPath: environment["BUDGET_ROOT"]!), list = environment["BUDGET_LIST"]!, out = environment["BUDGET_OUT"]!
        var tooling = LoomHostProfile.current.tooling
        (tooling.stringsPath, tooling.themeDirectory) = ("Telegram-Mac/en.lproj/Localizable.strings", "tools/loom/theme")
        let profile = try LoomHostProfileFile.load(URL(fileURLWithPath: environment["BUDGET_PROF"]!)).with(tooling: tooling)
        LoomHostProfile.current = profile
        for module in try FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: "\(environment["BUDGET_PROF"]!)/modules"), includingPropertiesForKeys: nil)
            where module.pathExtension == "loom" && !module.lastPathComponent.hasSuffix(".test.loom") {
            LoomHostModules.register("telegram:" + module.deletingPathExtension().lastPathComponent, text: try String(contentsOf: module, encoding: .utf8))
        }
        let files = try String(contentsOfFile: list, encoding: .utf8).split(separator: "\n").map(String.init)
        if !FileManager.default.fileExists(atPath: out) { FileManager.default.createFile(atPath: out, contents: nil) }
        let done = Set(try String(contentsOfFile: out, encoding: .utf8).split(separator: "\n").map { String($0.split(separator: "\t")[0]) })
        let handle = try XCTUnwrap(FileHandle(forWritingAtPath: out))
        handle.seekToEndOfFile()
        for file in files where !done.contains(file) {
            handle.write(Data("\(file)\t#start\n".utf8))
            var line = ""
            autoreleasepool {
                do {
                    let tools = LoomDeveloperTools(root: root, profile: profile, trust: .app)
                    let url = root.appendingPathComponent(file)
                    let registry = try tools.fixtureRegistry(for: url)
                    let report: [String: Any]
                    if side == "swift" {
                        let document = try tools.compileFixtureScreen(url, registry: registry)
                        let scenario = try LoomScenarioFile.load(beside: url).resolve(nil)
                        report = try tools.measureBudget(document, file: url, scenario: scenario, registry: registry, trust: .app)
                    } else {
                        var source = try String(contentsOf: url, encoding: .utf8)
                        do { _ = try tools.compile(url, source: source, registry: registry) }
                        catch let error as CompileError where error.isViewlessModule { source += "\nSpacer()\n" }
                        report = try tools.runnerBudget(screen: url, source: source, registry: registry)
                    }
                    line = String(decoding: try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]), as: UTF8.self)
                } catch {
                    line = "error: " + String(describing: error).replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\t", with: " ")
                }
            }
            handle.write(Data("\(file)\t\(line)\n".utf8))
        }
    }
}
