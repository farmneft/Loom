import Foundation

public struct LoomSecretTexts {
    private var texts: [String: String] = [:]

    public init() {}

    public subscript(name: String) -> String? { texts[name] }

    public mutating func set(_ text: String?, for name: String) -> Bool {
        guard !name.isEmpty, texts[name] != text else { return false }
        texts[name] = text
        return true
    }

    public func text(for name: String, format: String) -> String? {
        guard let secret = texts[name] else { return nil }
        guard let placeholder = format.range(of: "%@") else { return secret }
        return format.replacingCharacters(in: placeholder, with: secret)
    }
}
