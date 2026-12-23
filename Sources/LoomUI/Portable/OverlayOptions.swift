import Foundation
import LoomGeometry

public enum LoomParabola {
    static func points(from a: CGPoint, to b: CGPoint, elevation: CGFloat, count: Int = 10) -> [CGPoint] {
        LoomFlightPath.points(from: a, to: b, elevation: elevation, count: count)
    }
}
