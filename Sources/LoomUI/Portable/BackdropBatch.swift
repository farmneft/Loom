import Foundation
import LoomGeometry

enum LoomBackdropBatch {
    static let maximumSide = 8192

    static func pixels(_ clip: CGRect, scale: CGFloat) -> [Int]? {
        guard !clip.isInfinite else { return nil }
        guard !clip.isNull else { return [0, 0, 0, 0] }
        let edges = [clip.minX, clip.minY, clip.maxX, clip.maxY].map { $0 * scale }
        guard edges.allSatisfy({ abs($0) < 1e6 && abs($0 - $0.rounded()) < 1e-3 }) else { return nil }
        return edges.map { Int($0.rounded()) }
    }

    static func edges(_ edges: [Int], from origin: [Int]) -> [Int] {
        [edges[0] - origin[0], edges[1] - origin[1], edges[2] - origin[0], edges[3] - origin[1]]
    }

    static func frame(_ area: [Int], scale: CGFloat) -> CGRect {
        CGRect(x: CGFloat(area[0]) / scale, y: CGFloat(area[1]) / scale, width: CGFloat(area[2]) / scale, height: CGFloat(area[3]) / scale)
    }

    static func sharedArea(count: Int, stale isStale: (Int) -> Bool, below: (Int) -> [Int], area: (Int) -> [Int]) -> [Int]? {
        var stale = Set<Int>(), box = [Int.max, Int.max, 0, 0], sum = 0
        for index in 0..<count where isStale(index) || below(index).contains(where: stale.contains) {
            let area = area(index)
            stale.insert(index)
            box = [min(box[0], area[0]), min(box[1], area[1]), max(box[2], area[0] + area[2]), max(box[3], area[1] + area[3])]
            sum += area[2] * area[3]
        }
        let width = box[2] - box[0], height = box[3] - box[1]
        guard stale.count > 1, width <= maximumSide, height <= maximumSide, width * height <= sum * 3 / 2 else { return nil }
        return [box[0], box[1], width, height]
    }
}
