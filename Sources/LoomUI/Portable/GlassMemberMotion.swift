import Foundation
import LoomCore

enum LoomGlassMemberStep: Equatable {
    case settle(CGRect)
    case follow(from: CGRect?)
    case wait(at: CGRect, moves: Bool)

    static func next(to frame: CGRect, from held: CGRect?, initialFrame: CGRect, start: Double, now: Double, visible: () -> CGRect?) -> Self {
        guard let held else {
            guard initialFrame != frame else { return .settle(frame) }
            return start > now ? .wait(at: initialFrame, moves: true) : .follow(from: initialFrame)
        }
        guard start > now else { return .follow(from: nil) }
        return visible().map { .wait(at: $0, moves: true) } ?? .wait(at: held, moves: false)
    }
}

enum LoomGlassMemberPress {
    struct Spring: Equatable {
        static let placement = Spring(mass: 5, stiffness: 900, damping: 88, duration: 0.3)

        let mass: CGFloat
        let stiffness: CGFloat
        let damping: CGFloat
        let duration: Double

        func speed(settling: Double) -> Float { Float(settling / duration) }
    }

    static func changes(from current: CGFloat, to scale: CGFloat, holds: @autoclosure () -> Bool) -> Bool {
        current != scale && holds()
    }

    static func kept<Layer: AnyObject, Frame>(_ previous: [(layer: Layer, frame: Frame)], in placed: [Layer]) -> [(layer: Layer, frame: Frame)] {
        previous.filter { entry in placed.contains { $0 === entry.layer } }
    }

    static func scaled(_ frame: CGRect, by scale: CGFloat, around anchor: CGPoint) -> CGRect {
        guard scale != 1 else { return frame }
        return CGRect(x: anchor.x + (frame.minX - anchor.x) * scale, y: anchor.y + (frame.minY - anchor.y) * scale,
                      width: frame.width * scale, height: frame.height * scale)
    }

    static func offset(of frame: CGRect, around anchor: CGPoint, scaleX: CGFloat, scaleY: CGFloat) -> CGPoint {
        CGPoint(x: (scaleX - 1) * (frame.midX - anchor.x), y: (scaleY - 1) * (frame.midY - anchor.y))
    }
}
