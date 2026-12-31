// Real system input through CGEvent. Coordinates are global points, origin at the top left of the screen.
//   input check | window <pid> | move x y | click x y | type text
//   input scroll x y dx dy [hold]   trackpad gesture with phases and momentum; "hold" leaves the fingers down for 3 s
import AppKit
import ApplicationServices

let args = Array(CommandLine.arguments.dropFirst())
let source = CGEventSource(stateID: .hidSystemState)

func pause(_ ms: Double) { usleep(useconds_t(ms * 1000)) }
func mouse(_ type: CGEventType, _ point: CGPoint) {
    CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
    pause(40)
}
func wheel(_ dx: Double, _ dy: Double, phase: Int64, momentum: Int64, at point: CGPoint) {
    guard let event = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2, wheel1: Int32(dy), wheel2: Int32(dx), wheel3: 0) else { return }
    event.location = point
    event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
    event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
    event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
    event.post(tap: .cghidEventTap)
    pause(12)
}
func number(_ i: Int) -> Double { Double(args[i])! }
func point() -> CGPoint { CGPoint(x: number(1), y: number(2)) }

switch args.first {
case "check":
    print("accessibility=\(AXIsProcessTrusted()) screenCapture=\(CGPreflightScreenCaptureAccess()) postEvents=\(CGPreflightPostEventAccess())")
    print("screen=\(CGDisplayBounds(CGMainDisplayID()))")
case "window":
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
    let found = list.filter { ($0[kCGWindowOwnerPID as String] as? Int) == Int(args[1]) }.map { info -> (Int, CGRect) in
        var rect = CGRect.zero
        CGRectMakeWithDictionaryRepresentation(info[kCGWindowBounds as String] as! CFDictionary, &rect)
        return (info[kCGWindowNumber as String] as! Int, rect)
    }.max { $0.1.width * $0.1.height < $1.1.width * $1.1.height }
    guard let (id, r) = found else { exit(1) }
    print(id, Int(r.minX), Int(r.minY), Int(r.width), Int(r.height))
case "move":
    mouse(.mouseMoved, point())
case "click":
    mouse(.mouseMoved, point()); mouse(.leftMouseDown, point()); mouse(.leftMouseUp, point())
case "type":
    for character in args[1] {
        let units = Array(String(character).utf16)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)!
            event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            event.post(tap: .cghidEventTap)
            pause(25)
        }
    }
case "swipe":
    // input swipe x y dx holdms: two fingers sideways, no momentum, the fingers lift after holdms
    let at = point(), dx = number(3)
    mouse(.mouseMoved, at)
    // A trackpad's "began" already carries movement, and a row only takes a swipe that starts sideways.
    wheel(dx / 24, 0, phase: 1, momentum: 0, at: at)
    for _ in 0 ..< 23 { wheel(dx / 24, 0, phase: 2, momentum: 0, at: at); pause(4) }
    pause(number(4))
    wheel(0, 0, phase: 4, momentum: 0, at: at)
case "drag":
    // input drag x y dx holdms: the same movement with the mouse button down
    let from = point(), dx = number(3)
    mouse(.mouseMoved, from)
    mouse(.leftMouseDown, from)
    for i in 1 ... 24 { mouse(.leftMouseDragged, CGPoint(x: from.x + dx * Double(i) / 24, y: from.y)) }
    pause(number(4))
    mouse(.leftMouseUp, CGPoint(x: from.x + dx, y: from.y))
case "scroll":
    let at = point(), dx = number(3), dy = number(4), hold = args.count > 5
    mouse(.mouseMoved, at)
    wheel(0, 0, phase: 1, momentum: 0, at: at)
    for _ in 0 ..< 20 { wheel(dx / 20, dy / 20, phase: 2, momentum: 0, at: at) }
    if hold { pause(3000) }
    wheel(0, 0, phase: 4, momentum: 0, at: at)
    if !hold {
        var vx = dx / 20, vy = dy / 20
        wheel(vx, vy, phase: 0, momentum: 1, at: at)
        for _ in 0 ..< 40 { vx *= 0.9; vy *= 0.9; wheel(vx, vy, phase: 0, momentum: 2, at: at) }
        wheel(0, 0, phase: 0, momentum: 3, at: at)
    }
default:
    exit(2)
}
