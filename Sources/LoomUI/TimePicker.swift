import Foundation
import LoomCore
@_exported import struct LoomCore.LoomTimeValue

extension LoomView {
    public var focusesKeyField: Bool {
        guard let responder = window?.firstResponder as? LoomKeyFieldResponder else { return false }
        return responder.view === self
    }

    public static let keyFieldKeyCodes: [UInt16] = [48, 123, 124]

    public func keyFieldTakes(_ keyCode: UInt16) -> Bool {
        LoomView.keyFieldKeyCodes.contains(keyCode) && focusesKeyField
    }

    func timePicker(at p: CGPoint) -> TimePickerLayer? {
        guard renderer.timePickersCount > 0, let e = hit(runtime.root, p, { $0.kind == .timePicker })?.0 else { return nil }
        return e.renderObject as? TimePickerLayer
    }

    func timePickerMouseDown(_ p: CGPoint) -> Bool {
        guard let layer = timePicker(at: p) else { return false }
        layer.view = self
        if layer.isEnabled, let index = layer.field(at: layer.convert(p, from: content)) { layer.focus(index) }
        return true
    }

    func timePickerChanged(_ picker: TimePickerLayer, _ e: Element, _ time: LoomTimeValue) {
        if !editedKeyFields.contains(where: { $0 === picker }) { editedKeyFields.append(picker) }
        nativeChanged(e, time.value)
    }

    func resyncEditedKeyFields() {
        let edited = editedKeyFields
        editedKeyFields.removeAll()
        for field in edited {
            if let e = field.owner { field.configure(e, theme: renderer.theme) }
        }
    }
}

protocol LoomKeyFieldLayer: AnyObject {
    var view: LoomView? { get }
    var owner: Element? { get }
    var acceptsFocus: Bool { get }
    func becameFocused() -> Bool
    func resignedFocus()
    func keyDown(_ event: LoomInputEvent) -> Bool
}

extension LoomKeyFieldLayer {
    var isBusy: Bool {
        guard let view, let owner else { return false }
        return view.isBusy(owner)
    }
}

final class TimePickerLayer: LoomLayer, LoomKeyFieldLayer {
    struct Style: Equatable {
        var text: CGColor
        var separator: CGColor
        var accent: CGColor
        var selected: CGColor

        init(_ theme: LoomTheme) {
            text = theme.color(nil, default: "text")
            separator = theme.color(nil, default: "secondary")
            accent = theme.color(nil, default: "accent")
            selected = theme.color(nil, default: "accentText")
        }
    }

    static let font = LoomFont.systemFont(ofSize: 13)

    weak var view: LoomView?
    private var input: LoomKeyFieldResponder?
    var responder: LoomKeyFieldResponder {
        if let input { return input }
        let responder = LoomKeyFieldResponder()
        responder.field = self
        input = responder
        return responder
    }
    private(set) var palette = Style(.light)
    var speech: LoomTimePickerSpeech {
        LoomTimePickerSpeech(time, label: label) { [environment = view?.runtime.environment] in environment?.localized($0) }
    }
    private(set) var label = ""
    private(set) var isEnabled = true
    private var state = LoomTimePickerState()
    private var layout: LoomTimePickerLayout?
    private(set) var fieldLayers: [LoomTimeTextLayer] = []
    private(set) var separators = [LoomTimeTextLayer(), LoomTimeTextLayer()]
    private var fieldElements: [LoomTimeFieldElement] = []
    private var group: LoomTimePickerAccessibility?
    var accessibilityGroup: LoomTimePickerAccessibility {
        if let group { return group }
        let group = LoomTimePickerAccessibility(picker: self)
        self.group = group
        return group
    }

    var time: LoomTimeValue { state.time }
    var focusedField: Int? { state.focusedField }

    override init() {
        super.init()
        for s in separators { addSublayer(s) }
    }

    override init(layer: Any) { super.init(layer: layer) }

    required init?(coder: NSCoder) { fatalError() }

    override var contentsScale: CGFloat {
        didSet { if contentsScale != oldValue { setNeedsLayout() } }
    }

    func reset() {
        if isFocused { view?.window?.makeFirstResponder(nil) }
        state.end()
        input?.field = nil
        input = nil
        group?.picker = nil
        group = nil
        for field in fieldElements { field.picker = nil }
        fieldElements.removeAll()
    }

    override func configure(_ e: Element, theme: LoomTheme) {
        let palette = Style(theme)
        let paletteChanged = palette != self.palette
        self.palette = palette
        label = e.style.accessibilityLabel
        let enabled = !e.style.disabled
        if enabled != isEnabled {
            isEnabled = enabled
            if !enabled, isFocused { view?.window?.makeFirstResponder(nil) }
        }
        if state.show(LoomTimeValue(e.style.markers)) || fieldLayers.isEmpty {
            showTime()
        } else if paletteChanged {
            redraw()
        }
    }

    private func showTime() {
        if fieldLayers.count != time.fields.count { rebuildFields() }
        redraw()
    }

    private func rebuildFields() {
        let count = time.fields.count
        while fieldLayers.count > count { fieldLayers.removeLast().removeFromSuperlayer() }
        while fieldLayers.count < count {
            let l = LoomTimeTextLayer()
            l.radius = 4
            l.inset = CGSize(width: 6, height: 4)
            l.centered = true
            addSublayer(l)
            fieldLayers.append(l)
        }
        while fieldElements.count > count { fieldElements.removeLast().picker = nil }
        separators[1].isHidden = count < 3
    }

    var fieldAccessibilityElements: [LoomTimeFieldElement] {
        while fieldElements.count < fieldLayers.count {
            fieldElements.append(LoomTimeFieldElement(picker: self, index: fieldElements.count))
        }
        return fieldElements
    }

    var isFocused: Bool { input != nil && view?.window?.firstResponder === input }

    private func redraw() {
        let scale = max(1, contentsScale)
        let focused = isFocused || becoming ? focusedField : nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i, (l, digits)) in zip(fieldLayers, time.digits).enumerated() {
            l.configure(string: digits, color: focused == i ? palette.selected : palette.text, fill: focused == i ? palette.accent : nil, scale: scale)
        }
        for s in separators {
            s.configure(string: ":", color: palette.separator, fill: nil, scale: scale)
        }
        layoutFields()
        for layer in fieldLayers { layer.displayIfNeeded() }
        for layer in separators { layer.displayIfNeeded() }
        CATransaction.commit()
    }

    override func layoutSublayers() {
        super.layoutSublayers()
        if let last = fieldLayers.last, sublayers?.last !== last {
            for l in separators + fieldLayers { addSublayer(l) }
        }
        if fieldLayers.first?.contentsScale != max(1, contentsScale) {
            redraw()
            return
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layoutFields()
        CATransaction.commit()
    }

    private func layoutFields() {
        layout = LoomTimePickerLayout(size: bounds.size, fields: fieldLayers.map { $0.measure() }, separator: separators[0].measure())
        guard let layout else { return }
        for (l, frame) in zip(fieldLayers + separators, layout.fields + layout.separators) { l.frame = frame }
    }

    func field(at point: CGPoint) -> Int? { layout?.field(at: point) }

    func focus(_ index: Int) {
        guard responder.acceptsFirstResponder, fieldLayers.indices.contains(index) else { return }
        if isFocused {
            guard state.select(index) else { return }
            redraw()
            fieldAccessibilityElements[index].announceFocus()
        } else {
            state.aim(at: index)
            if view?.window?.makeFirstResponder(responder) != true { state.aim(at: nil) }
        }
    }

    private var becoming = false

    func becameFocused() -> Bool {
        guard isEnabled else { return false }
        state.begin()
        becoming = true
        redraw()
        becoming = false
        return true
    }

    func resignedFocus() {
        state.end()
        redraw()
    }

    var acceptsFocus: Bool { isEnabled }

    func keyDown(_ event: LoomInputEvent) -> Bool {
        guard isEnabled else { return true }
        switch LoomTimePickerState.key(event.keyCode, shift: event.eventModifiers.contains(.shift), busy: isBusy) {
        case let .digit(digit): type(digit)
        case let .move(right): focus(state.neighbor(right: right))
        case .leave:
            view?.focus(nil)
            view?.window?.makeFirstResponder(view?.acceptsFocus == true ? view : nil)
        case .ignored: break
        }
        return true
    }

    func type(_ digit: Int) {
        guard let entry = state.type(digit) else { return }
        if entry.advances { focus(state.neighbor(right: true)) }
        apply(entry.time)
    }

    func apply(_ value: LoomTimeValue) {
        state.apply(value)
        showTime()
        if let view, let e = owner { view.timePickerChanged(self, e, value) }
    }

    func adjust(_ index: Int, up: Bool) -> Bool {
        guard isEnabled, !isBusy, let value = state.adjust(index, up: up) else { return false }
        apply(value)
        return true
    }

    func isFieldFocused(_ index: Int) -> Bool { isFocused && focusedField == index }

    func fieldFrame(_ index: Int) -> CGRect {
        guard index < fieldLayers.count, let view else { return .zero }
        return view.screenRect(fieldLayers[index].frame, in: self)
    }

    var screenFrame: CGRect {
        view?.screenRect(bounds, in: self) ?? .zero
    }
}

final class LoomCodeCell {
    private static let font: LoomFont = {
        if #available(macOS 10.15, *) { return .monospacedSystemFont(ofSize: 24, weight: .medium) }
        return LoomFont.named("Menlo-Regular", size: 24) ?? .systemFont(ofSize: 24)
    }()

    let layer = CALayer()
    private var text: LoomTimeTextLayer?

    init() {
        layer.anchorPoint = .zero
        layer.cornerRadius = 10
        if #available(macOS 10.15, *) { layer.cornerCurve = .continuous }
        layer.masksToBounds = true
        layer.borderWidth = 1
        layer.delegate = LoomActionlessDelegate.shared
    }

    func place(in frame: CGRect, scale: CGFloat) {
        layer.bounds = CGRect(origin: .zero, size: frame.size)
        layer.position = frame.origin
        if let text { place(text, in: LoomCodeDigitMotion(size: text.measure(), scale: scale).frame) }
    }

    private func place(_ text: LoomTimeTextLayer, in frame: CGRect) {
        text.bounds = CGRect(origin: .zero, size: frame.size)
        text.position = frame.origin
    }

    func paint(_ digit: Int?, fill: CGColor, border: CGColor, color: CGColor, scale: CGFloat) {
        layer.backgroundColor = fill
        layer.borderColor = border
        if let text, let digit { text.configure(string: "\(digit)", color: color, fill: nil, scale: scale) }
    }

    func show(_ digit: Int?, color: CGColor, scale: CGFloat, animated: Bool) {
        if let old = text {
            text = nil
            if animated { leave(old, scale: scale) } else { old.removeFromSuperlayer() }
        }
        guard let digit else { return }
        let next = LoomTimeTextLayer()
        next.font = Self.font
        next.anchorPoint = .zero
        next.configure(string: "\(digit)", color: color, fill: nil, scale: scale)
        let motion = LoomCodeDigitMotion(size: next.measure(), scale: scale)
        place(next, in: motion.frame)
        layer.addSublayer(next)
        text = next
        if animated { appear(next, motion) }
    }

    private func appear(_ text: LoomTimeTextLayer, _ motion: LoomCodeDigitMotion) {
        let ease = LoomCodeDigitMotion.ease
        text.add(ease.animation(keyPath: "opacity", from: 0, to: 1), forKey: "opacity")
        text.add(ease.animation(keyPath: "position", from: NSValue(point: motion.start), to: NSValue(point: motion.frame.origin)), forKey: "position")
        let spring = LoomCodeDigitMotion.spring.animation(keyPath: "transform", from: NSValue(caTransform3D: CATransform3D(motion.small)), to: NSValue(caTransform3D: CATransform3D(motion.full)))
        spring.speed = LoomCodeDigitMotion.springSpeed(settling: spring.duration)
        text.add(spring, forKey: "transform")
    }

    private func leave(_ text: LoomTimeTextLayer, scale: CGFloat) {
        let ease = LoomCodeDigitMotion.ease, motion = LoomCodeDigitMotion(size: text.bounds.size, scale: scale)
        let fade = ease.animation(keyPath: "opacity", from: text.presentation()?.opacity ?? text.opacity, to: 0)
        fade.delegate = LoomAnimationCompletion { [weak text] _ in text?.removeFromSuperlayer() }
        let shrink = ease.animation(keyPath: "transform", from: NSValue(caTransform3D: CATransform3D(motion.full)), to: NSValue(caTransform3D: CATransform3D(motion.gone)))
        for (key, animation) in [("opacity", fade), ("transform", shrink)] {
            animation.isRemovedOnCompletion = false
            animation.fillMode = .forwards
            text.add(animation, forKey: key)
        }
    }
}
