import LoomCompiler
import LoomCore
import XCTest

final class GlassMembershipTests: XCTestCase {
    private var runtime: LoomTestPage!

    private func roles(_ source: String) throws -> [String: LoomBlendingGlassRole] {
        runtime = LoomTestPage(document: try LoomCompiler.compile(source))
        var found: [String: LoomBlendingGlassRole] = [:]
        runtime.root.forEachDescendant { if !$0.style.id.isEmpty { found[$0.style.id] = LoomBlendingGlassRole($0, in: runtime.document, isRaised: $0.style.id == "raised") } }
        return found
    }

    func testOnlyUnchangedGlassMerges() throws {
        let changes = ["opacity(0.9)", "scale(1.1)", "scaleX(0.5)", "scaleY(0.5)", "rotation(10)", "blur(3)", "border(\"#FF0000\", width: 1)", "shadow(4)", "background(\"#FF0000\")", "hoverColor(\"#FF0000\")", "pressColor(\"#FF0000\")",
                       "rowPin(from: 0)", "scrollPath(offset: 0, at: [0])", "clip()", "mask(\"m\")", "rasterize()", "aboveNatives()", "belowNatives()", "blend(\"multiply\")", "hidden(true)",
                       "keyframes(opacity: [0, 1], duration: 1)", "keyframes(y: [0, 1], duration: 1)", "keyframes(blur: [0, 1], duration: 1)", "keyframes(background: [\"#FF0000\", \"#00FF00\"], duration: 1)"]
        let views = changes.enumerated().map { "ZStack {}.frame(width: 40, height: 40).glass(radius: 16).\($1).id(\"v\($0)\")" }
        let found = try roles("ZStack {\nZStack {}.glass(radius: 16).id(\"plain\")\nZStack {}.glass(radius: 16).id(\"raised\")\nZStack {}.offset(x: 4).id(\"empty\")\n\(views.joined(separator: "\n"))\n}")
        XCTAssertEqual(found["plain"], LoomBlendingGlassRole(isBoundary: false, isBlocked: false, hasGlass: true, isInteractive: false, paintsBetweenMembers: false))
        XCTAssertEqual(found["empty"], LoomBlendingGlassRole(isBoundary: false, isBlocked: false, hasGlass: false, isInteractive: false, paintsBetweenMembers: false))
        XCTAssertEqual(found["raised"]?.isBlocked, true)
        for (index, change) in changes.enumerated() { XCTAssertEqual(found["v\(index)"]?.isBlocked, true, change) }
    }

    func testKindsAndMaterialsDecideTheRole() throws {
        let found = try roles("""
        ZStack {
            Rect().id("rect")
            Circle().id("circle")
            Text("a").id("text")
            ScrollView { Text("b") }.id("scroll")
            ZStack {}.glassGroup(spacing: 5).id("inner")
            ZStack {}.glass(radius: 16, clip: true).id("clips")
            ZStack {}.glass(radius: 16, interactive: true).id("interactive")
        }
        """)
        XCTAssertEqual(found.filter { $0.value.paintsBetweenMembers }.keys.sorted(), ["circle", "rect"])
        XCTAssertEqual(found.filter { $0.value.isBoundary }.keys.sorted(), ["inner"])
        XCTAssertEqual(found.filter { $0.value.isInteractive }.keys.sorted(), ["interactive"])
        XCTAssertEqual(found.filter { $0.value.isBlocked }.keys.sorted(), ["clips", "scroll"])
        XCTAssertEqual(found.filter { $0.value.blocksChildren(joined: true) }.keys.sorted(), ["circle", "clips", "interactive", "rect", "scroll"])
    }

    func testGlassThatDoesNotJoinKeepsItsChildrenOut() throws {
        let found = try roles("""
        ZStack {
            ZStack {}.glass(radius: 16).id("plain")
            ZStack {}.glass(radius: 16, clip: true).id("clips")
            ZStack {}.id("empty")
        }
        """)
        XCTAssertEqual(found.filter { $0.value.canJoin }.keys.sorted(), ["plain"])
        XCTAssertEqual(found.filter { $0.value.blocksChildren(joined: true) }.keys.sorted(), ["clips"])
        XCTAssertEqual(found.filter { $0.value.blocksChildren(joined: false) }.keys.sorted(), ["clips", "plain"])
    }

    func testAPathJoinsOnlyWhereItsShapeCanMerge() throws {
        runtime = LoomTestPage(document: try LoomCompiler.compile("ZStack { Rect(\"M30 0 L60 60 L0 60 Z\").glass(radius: 16).id(\"path\") }"))
        var path: Element?
        runtime.root.forEachDescendant { if $0.style.id == "path" { path = $0 } }
        let element = try XCTUnwrap(path)
        XCTAssertFalse(LoomBlendingGlassRole(element, in: runtime.document, isRaised: false).canJoin)
        XCTAssertTrue(LoomBlendingGlassRole(element, in: runtime.document, mergesPaths: true, isRaised: false).canJoin)
    }

    func testAnEmptyConditionIsNoPlainLeaf() throws {
        runtime = LoomTestPage(document: try LoomCompiler.compile("state on = true\nZStack { Text(\"leaf\").id(\"leaf\"); if !on { Text(\"nothing\") } }"))
        var empty: [Element] = [], leaf: Element?
        func collect(_ e: Element) {
            for child in e.children {
                if child.kind.isTransparent, child.children.isEmpty { empty.append(child) }
                if child.style.id == "leaf" { leaf = child }
                collect(child)
            }
        }
        collect(runtime.root)
        XCTAssertFalse(empty.isEmpty)
        XCTAssertFalse(empty.contains(where: LoomGlassMembership.isPlainLeaf))
        XCTAssertTrue(LoomGlassMembership.isPlainLeaf(try XCTUnwrap(leaf)))
    }
}
