import Foundation
import XCTest
@testable import LoomCompiler
@testable import LoomCore

/// CI only: the Rust sets "skin" and "skinReplacement" against `LoomSkinPackage.permits` of the app, over the same pages.
final class SkinRulesCompareTests: XCTestCase {
    static func permits(_ document: Document, replacing: Bool) -> Bool {
        var checked = document
        if !replacing {
            for index in checked.nodes.indices where checked.nodes[index].kind == .media {
                guard checked.nodes[index].prop(.image) == .constant(.string("skin.status")) else { return false }
                checked.nodes[index].kind = .image
            }
        }
        let inputs: Set<NodeKind> = [.textField, .searchField, .tokenField, .codeField, .colorPicker, .timePicker]
        guard !document.nodes.contains(where: { inputs.contains($0.kind) }),
              document.nodes.count <= 2048, document.exprs.count <= 8192, document.state.count <= 128,
              document.sources.count <= 8, document.actions.count <= 512, document.vectors.isEmpty,
              document.meta.allSatisfy({ $0.key == "contractVersion" }),
              LoomRuntimeLimits.fitsValueBudget(document.state.map(\.initial)),
              LoomSandboxViews.viewViolation(checked, profile: .pluginBackground) == nil,
              LoomSandboxViews.surfaceViolation(checked, profile: .pluginBackground) == nil,
              LoomScreenContract(document).events.isEmpty else { return false }
        return document.functions.allSatisfy { !replacing && ["skin.account", "skin.open", "skin.switchAccount", "skin.night", "skin.status", "skin.show"].contains($0) }
    }

    private var compared = 0, refused = 0, unopened = 0
    private var differences: [String] = []

    private func compare(_ document: Document, _ name: String) {
        // The app decodes the bytes of the package before it asks.
        guard let decoded = try? Document(data: document.encoded()) else { return }
        for (set, replacing) in [("skin", false), ("skinReplacement", true)] {
            let swift = Self.permits(decoded, replacing: replacing)
            let plain = LoomRustSession(document: decoded, trust: .untrusted)
            // A page that does not open without a set has nothing to compare.
            guard plain.exceeded == nil, plain.failure == nil else { unopened += 1; continue }
            let session = LoomRustSession(document: decoded, trust: .untrusted, pageRules: set)
            let rust = session.exceeded == nil && session.failure == nil
            compared += 1
            if !swift { refused += 1 }
            if swift != rust { differences.append("\(set) \(name): Swift \(swift), Rust \(rust) \(session.exceeded ?? "")") }
        }
    }

    private func pages() throws -> [(String, Document)] {
        var found: [(String, Document)] = []
        let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let root = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for folder in [here.appendingPathComponent("Pages"), root.appendingPathComponent("Sources"), root.appendingPathComponent("Devkit"),
                       root.appendingPathComponent("Tests"), root.appendingPathComponent("Benchmarks"), root.appendingPathComponent("docs")] {
            let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
            while let url = walk?.nextObject() as? URL {
                guard url.pathExtension == "loom", let source = try? String(contentsOf: url, encoding: .utf8),
                      let document = try? LoomCompiler.compile(source) else { continue }
                found.append((url.lastPathComponent, document))
            }
        }
        let written = [
            "VStack { Text(\"a\"); Image(\"b\") }", "Media(\"skin.status\")", "Media(\"other\")", "state a = 1\nVStack { Text(a).onTap { a += 1 } }",
            "VStack { Text(\"a\").onTap { emit(\"go\") } }", "state s = \"\"\nTextField(\"n\", text: $s)", "Text(\"a\").padding(4).glass()",
            "for i in range(3) key i { Text(i).backdrop(material: \"menu\") }", "meta contractVersion = 2\nText(\"a\")", "meta title = \"x\"\nText(\"a\")",
            "ScrollView { List { for i in range(100) key i { Text(i) } } }", "Scene3D()", "Slider(0.5)", "Toggle(isOn: true)",
        ]
        for source in written { if let document = try? LoomCompiler.compile(source) { found.append((source, document)) } }
        return found
    }

    func testTheRustSetsAnswerAsTheSwiftRule() throws {
        let bases = try pages()
        var random = SystemRandomNumberGenerator()
        _ = random.next()
        var seed: UInt64 = 0x5eed
        func below(_ count: Int) -> Int {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return Int(seed % UInt64(max(1, count)))
        }
        let kinds = (0 ... 80).compactMap { NodeKind(rawValue: UInt8($0)) }
        let functions = ["skin.account", "skin.open", "skin.switchAccount", "skin.night", "skin.status", "skin.show", "app.open", "store.get"]
        var changes: [(String, (inout Document) -> Void)] = []
        func add(_ node: Node, to document: inout Document) {
            guard document.nodes.indices.contains(Int(document.root)) else { return }
            document.nodes.append(node)
            document.nodes[Int(document.root)].children.append(Int32(document.nodes.count - 1))
        }
        for kind in kinds { changes.append(("add \(kind)", { add(Node(kind: kind), to: &$0) })) }
        for image in ["skin.status", "photo", ""] {
            changes.append(("media \(image)", { add(Node(kind: .media, props: [Prop(.image, .constant(.string(image)))]), to: &$0) }))
        }
        for key in [PropKey.backdrop, .shader, .svg, .particles, .physics] {
            for value in [Value.string("x"), .record(["blur": .int(4)]), .record(["material": .string("menu")])] {
                changes.append(("\(key) \(value)", { add(Node(kind: .vstack, props: [Prop(key, .constant(value))]), to: &$0) }))
            }
        }
        for count in [2040, 2048, 2060] { changes.append(("views \(count)", { d in while d.nodes.count < count { add(Node(kind: .text), to: &d) } })) }
        for count in [128, 129] { changes.append(("states \(count)", { d in while d.state.count < count { d.state.append(StateSlot(name: "extra\(d.state.count)", initial: .null)) } })) }
        for count in [8192, 8193] { changes.append(("exprs \(count)", { d in while d.exprs.count < count { d.exprs.append(Expr(code: [])) } })) }
        for count in [512, 513] { changes.append(("actions \(count)", { d in while d.actions.count < count { d.actions.append(Action(ops: [])) } })) }
        for count in [8, 9] {
            changes.append(("sources \(count)", { d in
                d.functions.append("skin.account"); d.state.append(StateSlot(name: "from", initial: .null))
                d.sources += Array(repeating: Source(slot: Int32(d.state.count - 1), function: Int32(d.functions.count - 1), args: []), count: count)
            }))
        }
        changes.append(("emit", { $0.actions.append(Action(ops: [.emit(name: "go", args: [])])) }))
        for name in functions { changes.append(("function \(name)", { $0.functions.append(name) })) }
        for key in ["contractVersion", "title", "sensitive"] { changes.append(("meta \(key)", { $0.meta = [key: .int(2)] })) }
        for size in [100, 500 << 10, 513 << 10] { changes.append(("big state \(size)", { $0.state.append(StateSlot(name: "big", initial: .string(String(repeating: "a", count: size)))) })) }
        changes.append(("deep state", { d in
            var value = Value.int(1)
            for _ in 0 ..< 18 { value = .list([value]) }
            d.state.append(StateSlot(name: "deep", initial: value))
        }))

        for (name, document) in bases { compare(document, name) }
        // Every change on a few plain pages, then random pairs on any page.
        let plain = bases.filter { $0.1.nodes.count < 40 }.prefix(40)
        for (name, document) in plain {
            for (what, change) in changes {
                var broken = document
                change(&broken)
                compare(broken, "\(name) + \(what)")
            }
        }
        for _ in 0 ..< 12_000 {
            var broken = bases[below(bases.count)].1
            var what: [String] = []
            for _ in 0 ... below(3) {
                let pick = changes[below(changes.count)]
                if pick.0.hasPrefix("views") || pick.0.hasPrefix("exprs") { continue }
                pick.1(&broken); what.append(pick.0)
            }
            if below(3) == 0, broken.nodes.count > 1 {
                broken.nodes[below(broken.nodes.count)].props = []
                what.append("props dropped")
            }
            compare(broken, what.joined(separator: ", "))
        }
        print("SKIN bases=\(bases.count) compared=\(compared) refusedBySwift=\(refused) unopened=\(unopened) differences=\(differences.count)")
        for line in Set(differences.map { String($0.prefix(300)) }).sorted().prefix(40) { print("SKINDIFF \(line)") }
        XCTAssertGreaterThan(compared, 20_000)
        XCTAssertEqual(differences.count, 0)
    }
}
