import Foundation

public enum LoomFlightPath {
    public static func points(from start: CGPoint, to end: CGPoint, elevation: CGFloat, count: Int = 10) -> [CGPoint] {
        let middle = start.y + (start.y > end.y ? elevation : -elevation)
        let straight = abs(start.y - end.y) < 5 && abs(start.x - end.x) < 5
        return (0..<count).map { index in
            let k = CGFloat(index) / CGFloat(count - 1)
            let x = start.x * (1 - k) + end.x * k
            if straight { return CGPoint(x: x, y: start.y * (1 - k) + end.y * k) }
            return CGPoint(x: x, y: start.y * 2 * (k - 0.5) * (k - 1) - middle * 4 * k * (k - 1) + end.y * 2 * k * (k - 0.5))
        }
    }

    public static func point(on path: [CGPoint], at progress: Double) -> CGPoint? {
        guard let first = path.first else { return nil }
        guard path.count > 1, progress.isFinite else { return first }
        let place = CGFloat(max(0, min(1, progress))) * CGFloat(path.count - 1)
        let index = min(Int(place), path.count - 2), k = place - CGFloat(index)
        return CGPoint(x: path[index].x * (1 - k) + path[index + 1].x * k, y: path[index].y * (1 - k) + path[index + 1].y * k)
    }

    public static func scale(at progress: Double, peak: Double) -> Double {
        1 + (peak - 1) * (1 - abs(1 - 2 * max(0, min(1, progress))))
    }
}
