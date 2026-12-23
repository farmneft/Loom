import Foundation
import LoomCore

struct LoomSearchSlide: Equatable {
    enum Input: Equatable {
        case keeps
        case slides
        case stops
    }

    static let duration = 0.2

    let moves: Bool
    let offset: CGFloat?
    let input: Input

    init(from x: CGFloat, to target: CGFloat, presentedX: @autoclosure () -> CGFloat?, animated: Bool, state: LoomSearchFieldState) {
        moves = x != target
        offset = moves && animated ? (presentedX() ?? x) - target : nil
        if !moves {
            input = .keeps
        } else {
            input = animated && state == .focus ? .slides : .stops
        }
    }

    static func offset(from x: CGFloat, rendered: CGFloat, to target: CGFloat) -> CGFloat {
        x + rendered - target
    }
}
