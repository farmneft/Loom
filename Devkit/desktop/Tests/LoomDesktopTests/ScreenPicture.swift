@testable import LoomDesktop
import Foundation

extension Screen {
    func picture(at time: Double = 0) throws -> Data {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        Desktop.draw = { self.frame(self.initialSize, scale: $0, time: time) }
        defer {
            Desktop.draw = nil
            try? FileManager.default.removeItem(at: file)
        }
        guard try Desktop.run(self, Options(["picture.loom", "--shot", file.path])) else { throw Failure("no picture") }
        return try Data(contentsOf: file)
    }
}
