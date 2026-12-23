import LoomCore
import XCTest
@testable import LoomCompiler

final class ValueCompletionAfterComparisonTests: XCTestCase {
    func testAnEnumComparisonEarlierOnTheLineDoesNotReplaceTheValuesOfAModifier() {
        let declarations = "enum Tab { all, unread }\nstate tab: Tab = .all\n"
        let data = LoomCompletionData(colorTokens: ["accent", "text"], fontStyles: ["body", "title"])
        func labels(_ use: String) -> [String] {
            let source = declarations + use
            let caret = (source as NSString).range(of: "§").location
            return LoomCompletion.complete(source.replacingOccurrences(of: "§", with: ""), cursor: caret, data: data).items.map(\.label)
        }
        for (use, values) in [
            (#"Text("").color(tab == .all ? .ac§cent : .text)"#, ["accent"]),
            (#"Text("").color(tab != .all ? .accent : .te§xt)"#, ["text"]),
            (#"VStack { if tab == .all { Text("").font(.ti§) } }"#, ["title"]),
            (#"VStack { if tab == .un§ { Text("") } }"#, ["unread"]),
            (#"Text(tab != .al§l ? "" : "")"#, ["all"]),
            (#"Text("").color(tab == .un§read ? .accent : .text)"#, ["unread"]),
        ] {
            XCTAssertEqual(labels(use), values, use)
        }
    }
}
