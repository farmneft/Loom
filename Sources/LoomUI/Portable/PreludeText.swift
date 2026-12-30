import Foundation
import LoomCore

public final class LoomPreludeText {
    private let lock = NSLock()
    private var stored: Data
    private var packed = false
    private var digests: [String: String] = [:]
    @available(*, deprecated, message: "DOCREAD PreludeText.swift:9 byteCount")
    public let byteCount: Int

    @available(*, deprecated, message: "DOCREAD PreludeText.swift:11 init")
    public init(_ text: String) {
        stored = Data(text.utf8)
        byteCount = stored.count
    }

    @available(*, deprecated, message: "DOCREAD PreludeText.swift:16 text")
    public var text: String {
        String(decoding: bytes, as: UTF8.self)
    }

    @available(*, deprecated, message: "DOCREAD PreludeText.swift:20 bytes")
    var bytes: Data {
        #if canImport(Darwin)
        let (data, isPacked) = lock.withLock { (stored, packed) }
        guard isPacked else { return data }
        if #available(macOS 10.15, *), let raw = try? (data as NSData).decompressed(using: .lzfse) as Data, raw.count == byteCount {
            return raw
        }
        return Data()
        #else
        return lock.withLock { stored }
        #endif
    }

    @available(*, deprecated, message: "DOCREAD PreludeText.swift:33 isPacked")
    public var isPacked: Bool { lock.withLock { packed } }

    @available(*, deprecated, message: "DOCREAD PreludeText.swift:35 residentBytes")
    public var residentBytes: Int { lock.withLock { stored.count } }

    @available(*, deprecated, message: "DOCREAD PreludeText.swift:37 digest")
    public func digest(after tag: String) -> String {
        if let known = lock.withLock({ digests[tag] }) { return known }
        let made = LoomSHA256.digest(Array(tag.utf8) + bytes).map { String(format: "%02x", $0) }.joined()
        lock.withLock { digests[tag] = made }
        return made
    }

    @available(*, deprecated, message: "DOCREAD PreludeText.swift:44 pack")
    public func pack() {
        #if canImport(Darwin)
        guard #available(macOS 10.15, *) else { return }
        let data: Data? = lock.withLock { packed ? nil : stored }
        guard let data, let compact = try? (data as NSData).compressed(using: .lzfse) as Data, compact.count < data.count,
              (try? (compact as NSData).decompressed(using: .lzfse) as Data) == data else { return }
        lock.withLock {
            guard !packed else { return }
            stored = compact
            packed = true
        }
        #endif
    }
}
