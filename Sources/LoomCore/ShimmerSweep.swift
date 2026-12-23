import Foundation

public struct LoomShimmerSweep: Equatable {
    public static let staticPeriod: Double = 2

    public var area: CGSize
    public var origin: CGPoint
    public var band: CGFloat
    public var duration: Double
    public var isStatic: Bool
    public var vertical: Bool

    public init(area: CGSize, origin: CGPoint, band: CGFloat, duration: Double, isStatic: Bool, vertical: Bool) {
        self.area = area
        self.origin = origin
        self.band = band
        self.duration = duration
        self.isStatic = isStatic
        self.vertical = vertical
    }

    public init(_ gradient: LoomRecord, in size: CGSize) {
        func pair(_ name: String) -> CGPoint? {
            guard let xy = gradient[name]?.asList, xy.count == 2 else { return nil }
            return CGPoint(x: xy[0].asDouble ?? 0, y: xy[1].asDouble ?? 0)
        }
        vertical = gradient["vertical"]?.isTruthy ?? false
        isStatic = gradient["static"]?.isTruthy ?? false
        band = CGFloat(max(1, gradient["band"]?.asDouble ?? (vertical ? 250 : 320)))
        duration = max(0.05, gradient["duration"]?.asDouble ?? (isStatic ? 0.7 : 1.5))
        origin = pair("at") ?? .zero
        area = pair("within").flatMap { $0.x > 0 && $0.y > 0 ? CGSize(width: min($0.x, 16384), height: min($0.y, 16384)) : nil } ?? size
    }

    public var frame: CGRect {
        vertical
            ? CGRect(x: -origin.x, y: -origin.y - band, width: area.width, height: band)
            : CGRect(x: -origin.x - band, y: -origin.y, width: band, height: area.height)
    }

    public var motion: LoomShimmerMotion {
        let travel = (vertical ? area.height : area.width) + band
        return LoomShimmerMotion(travel: travel, duration: duration, isStatic: isStatic, vertical: vertical)
    }

    private func phase(at time: Double) -> Double {
        let period = isStatic ? max(Self.staticPeriod, duration) : duration
        return time - (time / period).rounded(.down) * period
    }

    public func frame(at time: Double) -> CGRect {
        let phase = phase(at: time)
        guard phase < duration else { return frame }
        let offset = motion.travel * CGFloat(LoomCurve(kind: .timing("easeOut"), duration: duration, delay: 0).progress(at: phase))
        return frame.offsetBy(dx: vertical ? 0 : offset, dy: vertical ? offset : 0)
    }

    public func rest(at time: Double) -> Double {
        let phase = phase(at: time)
        return phase < duration ? 0 : Self.staticPeriod - phase
    }
}

public struct LoomShimmerMotion: Hashable {
    public var travel: CGFloat
    public var duration: Double
    public var isStatic: Bool
    public var vertical: Bool

    public init(travel: CGFloat, duration: Double, isStatic: Bool, vertical: Bool) {
        self.travel = travel
        self.duration = duration
        self.isStatic = isStatic
        self.vertical = vertical
    }
}
