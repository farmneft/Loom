import Foundation
import LoomCore

struct Checkmark {
    static let fade = LoomCurve(kind: .timing("easeOut"), duration: 0.2, delay: 0)
    static let pop = LoomCurve(kind: .spring(mass: 5, stiffness: 900, damping: 88, springDuration: LoomCurve.settling(mass: 5, stiffness: 900, damping: 88)), duration: 0.3, delay: 0)
    static let hiddenScale = 0.2

    let link: ElementLink
    var turn: Int
    private var opacity: Track<Double>
    private var scale: Track<Double>

    init(_ e: Element, turn: Int) {
        (link, self.turn) = (e.link, turn)
        opacity = Track(Self.opacity(e))
        scale = Track(Self.scale(e))
    }

    private static func opacity(_ e: Element) -> Double { e.style.value == 0 ? 0 : 1 }

    private static func scale(_ e: Element) -> Double { e.style.value == 0 ? hiddenScale : 1 }

    var isMoving: Bool { opacity.running || scale.running }

    mutating func pose(_ e: Element, at time: Double) -> (opacity: Double, scale: Double) {
        (opacity.aim(Self.opacity(e), Self.fade, at: time), scale.aim(Self.scale(e), Self.pop, at: time))
    }
}

extension Painter {
    func checkmark(_ e: Element, _ c: Canvas, _ rect: CGRect) {
        let id = ObjectIdentifier(e)
        var mark = checkmarks[id].flatMap { $0.link === e.link && $0.turn == turn - 1 ? $0 : nil } ?? Checkmark(e, turn: turn)
        let pose = mark.pose(e, at: time)
        mark.turn = turn
        checkmarks[id] = mark
        if mark.isMoving { again(1.0 / 60) }
        guard pose.opacity > 0 else { return }
        var c = c
        let x = Double(rect.midX), y = Double(rect.midY)
        c.alpha *= pose.opacity
        c.t = Affine.translation(-x, -y).then(.scale(pose.scale, pose.scale)).then(.translation(x, y)).then(c.t)
        draw(e.style.checkmark, c, rect, Radii(), mode: "center", current: palette.ink(e.effectiveForeground, "text"), tint: nil)
    }
}
