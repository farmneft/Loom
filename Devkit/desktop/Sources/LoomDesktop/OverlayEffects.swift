import CLoomHost
import Foundation
import LoomCore
import LoomGeometry

struct EffectRequest {
    let name: String
    let target: String
    let origin: Value?
    let options: LoomOverlayOptions
    let duration: Double

    init?(play arguments: [Value]) {
        guard arguments.count >= 2, let name = arguments[0].asString, let target = arguments[1].asString else { return nil }
        options = LoomOverlayOptions(arguments.count > 2 ? arguments[2] : .null)
        (self.name, self.target, origin, duration) = (name, target, nil, options.duration(fallback: 3))
    }

    init?(fly arguments: [Value]) {
        guard arguments.count >= 3, let target = arguments[2].asString else { return nil }
        options = LoomOverlayOptions(arguments.count > 3 ? arguments[3] : .null)
        (name, self.target, origin, duration) = (arguments[0].asString ?? "", target, arguments[1], options.duration(fallback: 0.2))
    }
}

final class OverlayEffect {
    let name: String
    let start: Double
    private let size: CGSize
    private let path: [CGPoint]
    private let duration: Double
    private let peak: Double

    init(_ name: String, size: CGSize, path: [CGPoint], peak: Double, start: Double, duration: Double) {
        (self.name, self.size, self.path, self.peak, self.start, self.duration) = (name, size, path, peak, start, duration)
    }

    var moves: Bool { path.count > 1 }

    func frame(at time: Double) -> CGRect {
        let progress = duration > 0 ? (time - start) / duration : 1, center = LoomFlightPath.point(on: path, at: progress) ?? .zero
        let scale = moves ? CGFloat(LoomFlightPath.scale(at: progress, peak: peak)) : 1
        return CGRect(x: center.x - size.width * scale / 2, y: center.y - size.height * scale / 2, width: size.width * scale, height: size.height * scale)
    }
}

extension Screen {
    static let installEffectsLibrary: Void = {
        let parsers: [String: ([Value]) -> EffectRequest?] = ["effects.play": EffectRequest.init(play:), "effects.fly": EffectRequest.init(fly:)]
        for (name, parse) in parsers {
            LoomStandardLibrary.pluginActions[name] = { arguments, call in
                guard let screen = call.origin as? Screen, let request = parse(arguments) else { return }
                screen.effectRequests.append(request)
                loom_host_redraw()
            }
        }
    }()

    private static let effectLimit = 64

    func performEffectRequests(at time: Double) -> Bool {
        guard !effectRequests.isEmpty else { return false }
        let requests = effectRequests
        effectRequests = []
        for request in requests {
            guard let effect = overlayEffect(request, at: time) else {
                finish(request)
                continue
            }
            painter.effects.append(effect)
            clock.schedule(request.duration) { [weak self, weak effect] in
                guard let self, let effect else { return }
                self.painter.effects.removeAll { $0 === effect }
                self.finish(request)
            }
        }
        return true
    }

    private func finish(_ request: EffectRequest) {
        if let then = request.options.then { send(then) }
        loom_host_redraw()
    }

    private func overlayEffect(_ request: EffectRequest, at time: Double) -> OverlayEffect? {
        guard painter.effects.count < Self.effectLimit, let target = shownElement(request.target), painter.hasPicture(request.name) else { return nil }
        let end = rect(of: target), size = request.options.size(fallback: end.size), path: [CGPoint]
        guard size.width > 0, size.height > 0 else { return nil }
        if let origin = request.origin {
            guard !reducesMotion, request.duration > 0, let start = rect(of: origin) else { return nil }
            path = LoomFlightPath.points(from: CGPoint(x: start.midX, y: start.midY), to: CGPoint(x: end.midX, y: end.midY), elevation: request.options.elevation)
        } else {
            path = [request.options.center(in: end, rightToLeft: target.rightToLeft)]
        }
        return OverlayEffect(request.name, size: size, path: path, peak: request.options.scale, start: time, duration: request.duration)
    }

    private func shownElement(_ id: String) -> Element? {
        var found: Element?
        runtime.root.forEachDescendant { if found == nil, $0.style.id == id, LoomFocusTraversal.isVisible($0, in: runtime, forTab: false) { found = $0 } }
        return found
    }

    private func rect(of e: Element) -> CGRect { window(e).bounds(CGRect(origin: .zero, size: e.frame.size)) }

    private func rect(of origin: Value) -> CGRect? {
        origin.asString.map { shownElement($0).map(rect) } ?? LoomOverlayOptions.rect(origin)
    }
}

extension Painter {
    func hasPicture(_ name: String) -> Bool { art != nil || images.art(name) != nil }

    func paintEffects(on canvas: Canvas) {
        for effect in effects {
            let rect = effect.frame(at: time)
            if effect.moves { again(1.0 / 60) }
            if case let .bitmap(id, _)? = images.art(effect.name) {
                if loom_image_duration(id) > 0 { again(1.0 / 60) }
                _ = canvas.image(id, rect, picture: rect, Radii(), time: time - effect.start, tint: nil)
            } else {
                draw(effect.name, canvas, rect, Radii(), mode: "fit", current: palette.ink(.token("text"), "text"), tint: nil)
            }
        }
    }
}
