import XCTest
import Foundation
import LoomCore
@_spi(LoomDesktop) import LoomTools
import LoomUI

final class ShotProbeTests: XCTestCase {
    func testShootOnePage() throws {
        let environment = ProcessInfo.processInfo.environment
        let root = URL(fileURLWithPath: environment["CMP_ROOT"]!), out = URL(fileURLWithPath: environment["CMP_OUT"]!)
        var tooling = LoomHostProfile.current.tooling
        (tooling.stringsPath, tooling.themeDirectory) = ("Telegram-Mac/en.lproj/Localizable.strings", "tools/loom/theme")
        let profile = try LoomHostProfileFile.load(URL(fileURLWithPath: environment["CMP_PROF"]!)).with(tooling: tooling)
        LoomHostProfile.current = profile
        for module in try FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: "\(environment["CMP_PROF"]!)/modules"), includingPropertiesForKeys: nil)
            where module.pathExtension == "loom" && !module.lastPathComponent.hasSuffix(".test.loom") {
            LoomHostModules.register("telegram:" + module.deletingPathExtension().lastPathComponent, text: try String(contentsOf: module, encoding: .utf8))
        }
        let page = root.appendingPathComponent(environment["CMP_PAGE"]!)
        let name = page.deletingPathExtension().lastPathComponent
        let tools = LoomDeveloperTools(root: root, profile: profile, trust: .app)
        for theme in ["light", "dark"] {
            _ = try tools.shot(page, dark: theme == "dark", to: out.appendingPathComponent("\(name)-\(theme).png"))
        }
    }
}
