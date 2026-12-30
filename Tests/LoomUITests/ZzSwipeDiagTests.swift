#if DEBUG && os(macOS)
import AppKit
import XCTest
@testable import LoomUI

/// Not for the pull request: says which layer keeps the recorded swipe two points from its place.
final class ZzSwipeDiagTests: RustPageTestCase {
    func testWhereTheRowRests() throws {
        let source = """
        ScrollView { VStack(spacing: 0) {
            Rect().fill("#00aaff").frame(height: 60).fillWidth().reveal(leading: [["id": "read", "title": "Read", "color": "#aa00ff"]], trailing: [["id": "pin", "title": "Pin", "color": "#00aa00"], ["id": "delete", "title": "Delete", "color": "#ff0000", "destructive": true]]) { emit("reveal", action) }
            Rect().fill("#ffaa00").frame(height: 60).fillWidth()
        } }.background("#ffffff")
        """
        let tape: [(Double, Int64, CGFloat, CGFloat, CGFloat)] = [(0.000, 1, 0, 0, 200), (0.016, 2, -8, 0, 200), (0.032, 2, -24, 0, 200), (0.048, 2, -40, 1, 200), (0.200, 2, -30, 0, 200), (0.400, 2, -6, 0, 200), (0.600, 4, 0, 0, 200), (1.400, 1, 0, 0, 120), (1.416, 2, 20, 0, 120), (1.432, 2, 50, 0, 120), (1.448, 2, 60, 0, 120), (1.464, 4, 0, 0, 120)]
        _ = try playPage(source, size: CGSize(width: 300, height: 160)) { hand in
            let view = hand.view, start = ProcessInfo.processInfo.systemUptime, sign: CGFloat = LoomView.isScrollInverted ? 1 : -1
            func dump(_ name: String) {
                var found: [String] = []
                func walk(_ layer: CALayer) {
                    let tx = layer.affineTransform().tx, keys = (layer.animationKeys() ?? []).filter { $0.contains("translation") || $0.contains("position") }
                    let shown = layer.presentation()?.affineTransform().tx ?? tx
                    if abs(tx) > 0.01 || abs(shown) > 0.01 || !keys.isEmpty {
                        let ends = keys.compactMap { key -> String? in
                            guard let play = layer.animation(forKey: key) as? CAKeyframeAnimation, let values = play.values as? [NSNumber] else { return key }
                            return "\(key) \(values.first?.doubleValue ?? 0)>\(values.last?.doubleValue ?? 0) d\(play.duration) add\(play.isAdditive)"
                        }
                        found.append("[id \(layer.value(forKey: "diagId") ?? "-") parent \(layer.superlayer?.value(forKey: "diagId") ?? "-") children \(layer.sublayers?.count ?? 0) tx \(tx) shown \(shown) x \(layer.frame.minX) w \(layer.frame.width) \(ends.joined(separator: ","))]")
                    }
                    layer.sublayers?.forEach(walk)
                }
                if let root = view.layer { walk(root) }
                XCTFail("diag \(name) active \(view.isRevealActive) open \(view.isRevealOpen) \(found.joined(separator: " "))")
            }
            for (index, event) in tape.enumerated() {
                let (time, phase, dx, dy, x) = event
                view.revealSampleClock = { start + time }
                view.scrollWheel(with: wheel(dy: Int32(sign * dy), dx: Int32(sign * dx), phase: phase, at: start + time), at: CGPoint(x: x, y: 30))
                view.updateNow()
                CATransaction.flush()
                RunLoop.main.run(until: Date().addingTimeInterval(0.6))
                if index >= 10 { dump("\(index + 1)") }
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.8))
            dump("rest")
        }
    }
}
#endif
