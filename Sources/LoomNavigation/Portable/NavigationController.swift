import CLoomBridge
import Foundation
import LoomCore
import LoomCoreAnimation
import LoomGeometry

public final class LoomNavigationController<Screen: AnyObject> {
    public let stage: LoomNavigationStage
    public private(set) var screens: [Screen]
    public private(set) var displayed: Screen
    public var previous: Screen? { screens.dropLast().last }
    private var isLocked = false
    public var locked: Bool {
        get { isLocked }
        set { apply(.lock, flags: newValue ? 1 : 0) }
    }
    private let swipe = LoomSwipeBack()
    private var interaction: (active: LoomPage<LoomHost>, previous: LoomPage<LoomHost>)? {
        didSet {
            #if LOOM_PORTABLE
            stage.drag = nil
            #endif
        }
    }
    public var onDisplay: ((Screen) -> Void)?

    private var focus = ScreenFocus()
    private let stack: UInt64
    private var known: [UInt64: Screen]
    private var departing: UInt64 = 0

    public init(root: Screen) {
        screens = [root]
        displayed = root
        known = [Self.id(root): root]
        stack = loom_stack_new(Self.id(root))
        stage = LoomNavigationStage(frame: .zero)
    }

    deinit { loom_stack_free(stack) }

    private static func id(_ screen: Screen) -> UInt64 { UInt64(UInt(bitPattern: ObjectIdentifier(screen))) }

    @discardableResult
    package func apply(_ kind: LoomStackCommandKind, _ screen: Screen? = nil, other: Screen? = nil, index: Int = 0, flags: UInt32 = 0,
                       style: UInt8 = 0) -> (outcome: LoomStackOutcome, removed: [Screen]) {
        for screen in [screen, other] { if let screen { known[Self.id(screen)] = screen } }
        let outcome = send(kind, screen.map(Self.id) ?? 0, other: other.map(Self.id) ?? 0, index: index, flags: flags, style: style)
        return (outcome, read())
    }

    private func send(_ kind: LoomStackCommandKind, _ screen: UInt64, other: UInt64 = 0, index: Int = 0, flags: UInt32 = 0,
                      style: UInt8 = 0) -> LoomStackOutcome {
        loom_stack_command(stack, LoomStackCommand(screen: screen, other: other, index: index, flags: flags, kind: kind.rawValue, style: style))
    }

    package func screen(_ id: UInt64) -> Screen? { known[id] }

    private func read() -> [Screen] {
        var ids = [UInt64](repeating: 0, count: screens.count + 4)
        var count = loom_stack_read(stack, &ids, ids.count)
        if count > ids.count {
            ids = [UInt64](repeating: 0, count: count)
            count = loom_stack_read(stack, &ids, ids.count)
        }
        guard count >= 2 else { return [] }
        let before = screens
        screens = ids[2..<count].compactMap { known[$0] }
        displayed = known[ids[0]] ?? displayed
        isLocked = ids[1] != 0
        let kept = Set(ids[2..<count])
        let removed = before.filter { !kept.contains(Self.id($0)) }
        for screen in removed { forgetFocus(for: screen) }
        known = known.filter { kept.contains($0.key) || $0.key == ids[0] }
        return removed
    }

    public func setRoot(_ screen: Screen) { apply(.root, screen) }

    public func insert(_ screen: Screen, at index: Int) { apply(.insert, screen, index: index) }

    @discardableResult
    public func remove(_ screen: Screen) -> Bool { !apply(.drop, screen).removed.isEmpty }

    public func push(_ screen: Screen) { insert(screen, at: .max) }

    @discardableResult
    public func pop() -> Screen? { apply(.back).removed.first }

    @discardableResult
    public func replace(with screen: Screen, above root: Screen) -> [Screen] {
        apply(.push, screen, other: root, flags: LoomStackFlags.primary).removed
    }

    @discardableResult
    public func popToRoot() -> [Screen] { apply(.through).removed }

    public func beginSwipe<View: LoomHost>(active: LoomPage<View>, previous: LoomPage<View>, distanceThreshold: Bool) {
        locked = true
        stage.swipeBackUsesDistanceThreshold = distanceThreshold
        interaction = (active.hosted, previous.hosted)
        swipe.begin(on: stage, active: active, previous: previous)
    }

    public func trackSwipe(_ delta: CGFloat, geometry: LoomStageGeometry) -> CGFloat {
        guard let pair = interaction else { return 0 }
        return swipe.update(on: stage, delta: delta, geometry: geometry, active: pair.active.view, activeMetrics: pair.active.metrics,
                            previous: pair.previous.view, previousMetrics: pair.previous.metrics)
    }

    public func cancelSwipe(geometry: LoomStageGeometry, duration: TimeInterval, curve: LoomStageCurve?, animated: Bool) {
        guard let pair = interaction else { return }
        interaction = nil
        locked = false
        let hidden = previous
        swipe.cancel(on: stage, geometry: geometry, active: pair.active.view, activeMetrics: pair.active.metrics,
                     previous: pair.previous.view, previousMetrics: pair.previous.metrics, duration: duration, curve: curve,
                     animated: animated, previousStillHidden: { [weak self, weak hidden] in self?.displayed !== hidden })
    }

    public var interactiveX: CGFloat? { interaction.map { stage.logicalX(of: $0.previous.view) } }

    package func departure(animated: Bool, keeps: Bool, previousKeeps: Bool) -> LoomStackDeparture {
        let flags = (animated ? LoomStackFlags.animated : 0) | (keeps ? LoomStackFlags.keeps : 0) | (previousKeeps ? LoomStackFlags.previousKeeps : 0)
        return LoomStackDeparture(rawValue: send(.depart, departing, flags: flags).answer) ?? .stay
    }

    @discardableResult
    private func step(_ kind: LoomStackCommandKind, _ turn: UInt64) -> Bool {
        let answer = send(kind, turn).answer
        _ = read()
        return answer == 1
    }

    public func display<View: LoomHost>(_ screen: Screen, page: LoomPage<View>, replacing outgoing: LoomPage<View>?, push: Bool,
                                        geometry: LoomStageGeometry, duration: TimeInterval, interactiveX: CGFloat?,
                                        updateHeaders: () -> Void, departed: @escaping () -> Void, arrived: @escaping () -> Void,
                                        cleanup: @escaping () -> Void) {
        #if LOOM_PORTABLE
        if outgoing?.view.stageView?.isSliding == true { LoomHostMotion.advance(to: LoomHostMotion.now()) }
        #endif
        known[Self.id(screen)] = screen
        let section = LoomNavigationStage.sectionMotion
        let outgoingX = outgoing.map { stage.logicalX(of: $0.view) } ?? 0
        let plan = loom_stack_plan(stack, Self.id(screen), LoomStackChange(
            stage: geometry.input, incoming: page.metrics.route, outgoing: (outgoing?.metrics ?? page.metrics).route,
            base: duration, section: section?.duration ?? .nan, shift: section?.shift.map(Double.init) ?? .nan,
            from: outgoingX, finger: interactiveX.map(Double.init) ?? .nan, push: push, attached: page.view.isPlaced))
        let turn = plan.turn
        _ = read()
        let commit = {
            self.known[Self.id(screen)] = screen
            self.step(.commit, turn)
            self.onDisplay?(screen)
        }
        let leave = { [weak self] in
            self?.departing = turn
            departed()
        }
        let finish = { [weak self] in
            defer { cleanup() }
            guard let self, self.step(.current, turn) else { return }
            arrived()
            self.step(.unlock, turn)
        }
        defer { if interaction != nil { interaction = nil; swipe.removeUnderlays() } }
        guard let outgoing else {
            stage.attach(page.view)
            commit()
            leave()
            finish()
            updateHeaders()
            return
        }
        stage.transition(isPush: push, incoming: page, outgoing: outgoing, plan: plan, timing: section?.timing, commit: commit,
                         updateHeaders: updateHeaders, outgoingFinished: { [weak self] _ in if self?.step(.left, turn) == true { leave() } }, incomingFinished: { _ in finish() })
    }

    public func rememberFocus(for screen: Screen, in page: LoomHost, window: LoomHostWindow) {
        focus.remember(LoomFocusReturn(window.focusTarget, host: window.focusedHost), for: screen, page: page)
    }

    public func forgetFocus(for screen: Screen) { focus.forget(screen) }

    public func restoreFocus(for screen: Screen, in page: LoomHost, window: LoomHostWindow, over usual: LoomFocusTarget?) {
        guard let field = focus.take(for: screen, page: page, in: window) else { return }
        let chosen = window.focusTarget !== usual && LoomFocusReturn(window.focusTarget, host: window.focusedHost).isField(of: page)
        if !chosen { _ = window.focus(field) }
    }
}

extension LoomNavigationController {
    public func push(contentsOf pages: [Screen], display: (Screen) -> Void = { _ in }) {
        guard let last = pages.last else { return }
        for page in pages { push(page) }
        LoomStageTransaction.still { display(last) }
    }
}

package enum LoomStackCommandKind: UInt8 {
    case root, insert, drop, clear, lock, push, back, index, empty, close, remove, through, show, commit, current, unlock, left, depart
}

package enum LoomStackFlags {
    package static let animated: UInt32 = 1, clears: UInt32 = 2, showsDefault: UInt32 = 4, immediate: UInt32 = 8
    package static let always: UInt32 = 16, primary: UInt32 = 32, main: UInt32 = 64, requested: UInt32 = 128
    package static let forced: UInt32 = 2, specified: UInt32 = 1, upNext: UInt32 = 1
    package static let attached: UInt32 = 1, swiping: UInt32 = 2, leaves: UInt32 = 4
    package static let keeps: UInt32 = 2, previousKeeps: UInt32 = 4, shownKeeps: UInt32 = 8
}

package enum LoomStackDeparture: UInt8 {
    case release, detach, stay
}
