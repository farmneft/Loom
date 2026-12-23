import CLoomHost
import Foundation
import LoomCore

struct PathShape {
    private var verbs: [VectorVerb] = []
    private var points: [CGPoint] = []

    init(_ content: VectorContent, _ node: VectorNode, _ fit: Affine) {
        content.steps(node) { verb, places in
            verbs.append(verb)
            for place in places {
                let point = fit.apply(place.x, place.y)
                points.append(CGPoint(x: point.x, y: point.y))
            }
        }
    }

    func blended(_ to: PathShape, _ t: Double) -> PathShape? {
        guard verbs == to.verbs, points.count == to.points.count else { return nil }
        var out = to
        for i in points.indices { out.points[i] = points[i].blended(to.points[i], t) }
        return out
    }

    func trace(on c: Canvas) {
        var last = CGPoint.zero, start = CGPoint.zero, at = 0
        func next() -> CGPoint {
            at += 1
            return points[at - 1]
        }
        for verb in verbs {
            switch verb {
            case .move:
                start = next()
                last = start
                c.move(Double(last.x), Double(last.y))
            case .line:
                last = next()
                c.line(Double(last.x), Double(last.y))
            case .quad:
                let control = next(), end = next()
                c.cubic(Double(last.x + (control.x - last.x) * 2 / 3), Double(last.y + (control.y - last.y) * 2 / 3),
                        Double(end.x + (control.x - end.x) * 2 / 3), Double(end.y + (control.y - end.y) * 2 / 3), Double(end.x), Double(end.y))
                last = end
            case .cubic:
                let a = next(), b = next()
                last = next()
                c.cubic(Double(a.x), Double(a.y), Double(b.x), Double(b.y), Double(last.x), Double(last.y))
            case .close:
                loom_path_close()
                last = start
            }
        }
    }
}

final class PathMorph {
    private var data = ""
    private var size = CGSize.zero
    private var goal: PathShape?
    private var start: (shape: PathShape, time: Double, curve: LoomCurve)?

    func shown(_ data: String, _ size: CGSize, curve: LoomCurve?, at time: Double, _ shape: () -> PathShape?) -> PathShape? {
        if data != self.data || size != self.size {
            let before = current(at: time), next = shape()
            if data != self.data { start = curve.flatMap { curve in before.map { ($0, time, curve) } } }
            (self.data, self.size, goal) = (data, size, next)
        }
        guard let start, time - start.time < start.curve.delay + start.curve.duration else {
            self.start = nil
            return nil
        }
        return current(at: time)
    }

    private func current(at time: Double) -> PathShape? {
        guard let goal, let start else { return goal }
        return start.shape.blended(goal, start.curve.progress(at: time - start.time)) ?? goal
    }
}
