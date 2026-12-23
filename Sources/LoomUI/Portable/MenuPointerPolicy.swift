enum LoomMenuPointerPolicy {
    static let hoverCloseDelay = 0.1

    enum HoverClose: Equatable {
        case keep
        case cancel
        case schedule
    }

    static func hoverClose(inside: Bool, pending: Bool) -> HoverClose {
        if inside { return pending ? .cancel : .keep }
        return pending ? .keep : .schedule
    }

    static func closesSubmenu(at index: Int, parentRow: Int?, overSubmenu: Bool, rowUnderPointer: @autoclosure () -> Int?) -> Bool {
        guard index > 0, !overSubmenu else { return false }
        guard let parentRow else { return true }
        return rowUnderPointer() != parentRow
    }

    enum Forwarding: Equatable {
        case keep
        case click
        case move
        case wheel
    }

    static func forwarding(_ event: LoomMenuEventPolicy.EventKind, hitsMenu: @autoclosure () -> Bool) -> Forwarding {
        let forwarding: Forwarding
        switch event {
        case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown: forwarding = .click
        case .mouseMoved: forwarding = .move
        case .scrollWheel: forwarding = .wheel
        case .keyDown, .mouseEntered, .mouseExited, .other: return .keep
        }
        return hitsMenu() ? .keep : forwarding
    }
}
