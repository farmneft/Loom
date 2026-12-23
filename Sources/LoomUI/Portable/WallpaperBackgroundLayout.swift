import Foundation

enum LoomWallpaperBackground {
    static let stops = 9

    static func linearStops(from: [CGFloat], to: [CGFloat]) -> [(location: CGFloat, components: [CGFloat])] {
        (0 ..< stops).map { i in
            let f = CGFloat(i) / CGFloat(stops - 1)
            return (f, zip(from, to).map { $0 + ($1 - $0) * f })
        }
    }

    static func points(size: CGSize, rotation: CGFloat) -> (CGPoint, CGPoint) {
        let angle = rotation * .pi / 180
        let x = size.width * sin(angle) / size.height
        let y = cos(angle)
        let length = x * x + y * y
        let dx = x / length / 2, dy = y / length / 2
        return (CGPoint(x: 0.5 - dx, y: 0.5 + dy), CGPoint(x: 0.5 + dx, y: 0.5 - dy))
    }

    static func tileRects(bounds: CGSize, image: CGSize, tiled: Bool, fromBottom: Bool) -> [CGRect] {
        let rects = tileRects(bounds: bounds, image: image, tiled: tiled)
        guard fromBottom else { return rects }
        return rects.map { CGRect(x: $0.minX, y: bounds.height - $0.maxY, width: $0.width, height: $0.height) }
    }

    private static func tileRects(bounds: CGSize, image: CGSize, tiled: Bool) -> [CGRect] {
        let frame = CGSize(width: bounds.width, height: max(500, bounds.height))
        guard image.width > 0, image.height > 0, frame.width > 0 else { return [] }
        func fitted() -> CGSize {
            let s = min(frame.width / max(1, image.width), frame.height / max(1, image.height))
            return CGSize(width: floor(image.width * s), height: floor(image.height * s))
        }
        func filled() -> CGRect {
            let s = max(frame.width / max(1, image.width), frame.height / max(1, image.height))
            let size = CGSize(width: ceil(image.width * s), height: ceil(image.height * s))
            return CGRect(x: round((frame.width - size.width) / 2), y: round((frame.height - size.height) / 2), width: size.width, height: size.height)
        }
        let tile = fitted()
        guard tiled, tile.width > 0, tile.width < frame.width else { return [filled()] }
        var rects: [CGRect] = []
        var x: CGFloat = 0
        while x < frame.width, rects.count < 256 {
            rects.append(CGRect(x: x, y: (frame.height - tile.height) / 2, width: tile.width, height: tile.height))
            x += tile.width
        }
        return rects
    }

    static func centered(_ size: CGSize, in area: CGSize) -> CGRect {
        CGRect(x: floor((area.width - size.width) / 2), y: floor((area.height - size.height) / 2), width: size.width, height: size.height)
    }

    static func aspectFilled(_ source: CGSize, in bounds: CGSize) -> CGSize {
        guard source.width > 0, source.height > 0 else { return bounds }
        let scale = max(bounds.width / source.width, bounds.height / source.height)
        return CGSize(width: floor(source.width * scale), height: floor(source.height * scale))
    }

    static func fitted(_ source: CGSize, in bounds: CGSize) -> CGSize {
        guard source.width > 0, source.height > 0 else { return .zero }
        let scale = min(bounds.width / source.width, bounds.height / source.height)
        return CGSize(width: floor(source.width * scale), height: floor(source.height * scale))
    }
}
