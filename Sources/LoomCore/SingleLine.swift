import Foundation

public enum LoomSingleLine {
    public static func joined(_ text: String) -> String? {
        guard text.contains(where: \.isNewline) else { return nil }
        return text.split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    package static func flattened(_ text: String, selection: NSRange) -> (text: String, selection: NSRange)? {
        guard text.utf16.contains(10) else { return nil }
        let source = text as NSString
        func flat(_ string: String) -> String { string.replacingOccurrences(of: "\r\n", with: " ").replacingOccurrences(of: "\n", with: " ") }
        let start = flat(source.substring(to: selection.location)).utf16.count
        let end = flat(source.substring(to: selection.location + selection.length)).utf16.count
        return (flat(text), NSRange(location: start, length: end - start))
    }

    package static func editorSize(text: CGSize, viewport: CGSize) -> CGSize {
        CGSize(width: max(text.width + 10, viewport.width), height: text.height)
    }
}
