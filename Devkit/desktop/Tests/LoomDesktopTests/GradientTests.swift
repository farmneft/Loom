@testable import LoomDesktop
import LoomCompiler
import XCTest

final class GradientTests: XCTestCase {
    private let size = CGSize(width: 100, height: 40)

    private func open(_ views: String) throws -> Screen {
        try Screen(document: LoomCompiler.compile("ZStack { \(views) }"), title: "", size: size, state: [:])
    }

    private func shot(_ views: String, at time: Double = 0) throws -> Data { try open(views).picture(at: time) }

    func testAShimmerSweepsOverItsBase() throws {
        let shimmer = "Rect().gradient(type: \"shimmer\", colors: [\"#336699\", \"#ffffff\"], band: 40, duration: 1)", box = ".frame(width: 100, height: 40).cornerRadius(8)"
        let base = try shot("Rect().fill(\"#336699\")\(box)"), early = try shot(shimmer + box, at: 0.3), late = try shot(shimmer + box, at: 0.5)
        XCTAssertEqual(try shot(shimmer + box), base)
        XCTAssertNotEqual(early, base)
        XCTAssertNotEqual(early, late)
        XCTAssertEqual(try shot(shimmer + box, at: 1.3), early)
    }

    func testBlocksOfOneAreaShareTheSweep() throws {
        func block(_ width: Int, at x: Int) -> String {
            "Rect().gradient(type: \"shimmer\", colors: [\"#336699\", \"#ffffff\"], band: 60, duration: 1, within: [100, 40], at: [\(x), 0]).frame(width: \(width), height: 40)"
        }
        XCTAssertEqual(try shot("HStack(spacing: 0) { \(block(50, at: 0)); \(block(50, at: 50)) }", at: 0.4), try shot(block(100, at: 0), at: 0.4))
    }

    func testTheOutsideColorCutsTheCornersOfAShimmer() throws {
        let shimmer = "Rect().gradient(type: \"shimmer\", colors: [\"#336699\", \"#336699\"], outside: OUTSIDE).frame(width: 100, height: 40).cornerRadius(20)"
        let square = "Rect().fill(\"#336699\").frame(width: 100, height: 40)"
        XCTAssertEqual(try shot(shimmer.replacingOccurrences(of: "OUTSIDE", with: "\"clear\"")), try shot(square))
        XCTAssertNotEqual(try shot(shimmer.replacingOccurrences(of: "OUTSIDE", with: "\"#ff0000\"")), try shot(square))
    }

    func testOnlyAMovingShimmerAsksForEveryFrame() throws {
        func wake(_ options: String, at time: Double) throws -> Double? {
            let screen = try open("Rect().gradient(type: \"shimmer\", colors: [\"#336699\", \"#ffffff\"]\(options)).frame(width: 100, height: 40)")
            screen.frame(size, scale: 1, time: time)
            return screen.painter.wake
        }
        XCTAssertEqual(try XCTUnwrap(wake("", at: 0.5)), 1.0 / 60, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(wake(", static: true", at: 0.5)), 1.0 / 60, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(wake(", static: true", at: 1.5)), 0.5, accuracy: 1e-9)
    }
}
