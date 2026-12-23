import Foundation
import LoomCore

extension Painter {
    func shimmer(_ value: Value, _ c: Canvas, _ bounds: CGRect, _ own: Radii) -> Bool {
        guard case let .record(gradient) = value, gradient["type"]?.asString == "shimmer", let colors = gradient["colors"]?.asList, colors.count >= 2 else { return false }
        let inks = colors.map { palette.ink(ColorRef($0), "clear") }, fill = inks.count > 2 ? inks[2] : inks[0]
        let outside = gradient["outside"].flatMap { $0 == .null ? nil : palette.ink(ColorRef($0), "clear") }, radii = outside == nil ? own : Radii()
        let sweep = LoomShimmerSweep(gradient, in: bounds.size), band = sweep.frame(at: time), vertical = sweep.vertical
        let length = Double(vertical ? bounds.height : bounds.width), start = Double(vertical ? band.minY : band.minX), size = Double(sweep.band)
        c.fill(bounds, radii, inks[0])
        func half(_ from: Double, _ to: Double, _ first: Ink, _ last: Ink) {
            let low = c.snapped(max(0, min(length, from)), vertical: vertical), high = c.snapped(max(0, min(length, to)), vertical: vertical)
            guard low < high else { return }
            let part = vertical ? CGRect(x: 0, y: low, width: Double(bounds.width), height: high - low) : CGRect(x: low, y: 0, width: high - low, height: Double(bounds.height))
            c.clipping(part, Radii()) {
                $0.fill(bounds, radii, fill)
                $0.fill(bounds, radii, nil, gradient: Gradient(stops: [(from / length, first), (to / length, last)], angle: vertical ? 180 : 90))
            }
        }
        half(start, start + size / 2, inks[1].opaque(0), inks[1])
        half(start + size / 2, start + size, inks[1], inks[1].opaque(0))
        if let outside, outside.a > 0 { c.surround(bounds, own, outside) }
        again(max(sweep.rest(at: time), 1.0 / 60))
        return true
    }
}
