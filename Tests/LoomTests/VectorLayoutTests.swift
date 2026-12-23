import LoomGeometry
import XCTest
@testable import LoomCore

final class VectorLayoutTests: XCTestCase {
    private func content(align: UInt8, slice: Bool = false, viewBox: [Float] = [10, 20, 100, 50]) -> VectorContent {
        var c = VectorContent()
        c.viewBox = viewBox
        c.align = align
        c.slice = slice
        return c
    }

    private func numbers(_ t: CGAffineTransform) -> [CGFloat] { [t.a, t.b, t.c, t.d, t.tx, t.ty] }

    func testUnalignedDrawingStretchesToTheSize() {
        XCTAssertEqual(numbers(content(align: 0).placement(in: CGSize(width: 200, height: 200))), [2, 0, 0, 4, -20, -80])
    }

    func testAlignmentPlacesTheFreeSpace() {
        let size = CGSize(width: 200, height: 200)
        XCTAssertEqual(numbers(content(align: 1).placement(in: size)), [2, 0, 0, 2, -20, -40])
        XCTAssertEqual(numbers(content(align: 5).placement(in: size)), [2, 0, 0, 2, -20, 10])
        XCTAssertEqual(numbers(content(align: 9).placement(in: size)), [2, 0, 0, 2, -20, 60])
        XCTAssertEqual(numbers(content(align: 3).placement(in: CGSize(width: 300, height: 50))), [1, 0, 0, 1, 190, -20])
    }

    func testSliceCoversTheSize() {
        let size = CGSize(width: 200, height: 200)
        XCTAssertEqual(numbers(content(align: 4, slice: true).placement(in: size)), [4, 0, 0, 4, -40, -80])
        XCTAssertEqual(numbers(content(align: 5, slice: true).placement(in: size)), [4, 0, 0, 4, -140, -80])
    }

    private func node(fill: VectorPaint = .color(0xff), stroke: VectorPaint = .none, clip: Int32 = -1) -> VectorNode {
        var n = VectorNode()
        n.fill = fill
        n.stroke = stroke
        n.clip = clip
        return n
    }

    func testCostCountsPaintsClipsAndGroups() {
        var c = VectorContent()
        XCTAssertEqual(VectorLayerPlan(c).cost, 0)
        c.nodes = [node(), node(fill: .none), node(fill: .current, stroke: .color(1), clip: 0)]
        XCTAssertEqual(VectorLayerPlan(c).cost, 5)
        var group = VectorNode()
        group.group = true
        c.nodes = [group]
        XCTAssertEqual(VectorLayerPlan(c).cost, 0)
        group.opacity = 0.5
        c.nodes = [group]
        XCTAssertEqual(VectorLayerPlan(c).cost, 1)
        group.clip = 0
        c.nodes = [group]
        XCTAssertEqual(VectorLayerPlan(c).cost, 2)
        c.nodes = [node(fill: .gradient(0))]
        XCTAssertEqual(VectorLayerPlan(c).cost, 3)
        XCTAssertTrue(VectorLayerPlan(c).gradientPaint)
    }

    func testBudgetAndGradientsDecideWithoutARequest() {
        var c = VectorContent()
        c.nodes = Array(repeating: node(), count: 24)
        XCTAssertTrue(VectorLayerPlan(c).usesLayers(animated: false, rasterize: nil))
        c.nodes.append(node())
        let heavy = VectorLayerPlan(c)
        XCTAssertFalse(heavy.usesLayers(animated: false, rasterize: nil))
        XCTAssertTrue(heavy.usesLayers(animated: true, rasterize: nil))
        XCTAssertTrue(heavy.usesLayers(animated: false, rasterize: false))
        XCTAssertFalse(heavy.usesLayers(animated: true, rasterize: true))
        c.nodes = [node(fill: .gradient(0))]
        XCTAssertFalse(VectorLayerPlan(c).usesLayers(animated: false, rasterize: nil))
    }

    func testUnsupportedClipsAndGradientsAlwaysRasterize() {
        var c = VectorContent()
        var clip = VectorClip()
        c.clips = [clip]
        XCTAssertTrue(VectorLayerPlan(c).layerable)
        clip.userSpace = false
        c.clips = [clip]
        XCTAssertFalse(VectorLayerPlan(c).usesLayers(animated: true, rasterize: false))
        c.clips = []
        var gradient = VectorGradient()
        gradient.radial = true
        gradient.coords = [1, 2, 5, 1, 2, 0]
        c.gradients = [gradient]
        XCTAssertTrue(VectorLayerPlan(c).layerable)
        gradient.coords[3] = 0
        c.gradients = [gradient]
        XCTAssertFalse(VectorLayerPlan(c).layerable)
        gradient.coords[3] = 1
        gradient.spread = 1
        c.gradients = [gradient]
        XCTAssertFalse(VectorLayerPlan(c).layerable)
    }
}
