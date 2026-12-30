import Foundation
import LoomCore

public enum LoomScreenOrigin: Equatable {
    case bundled
    case skin
    case override(URL)
    case rejectedOverride(URL, String)
    case userPrelude(URL)
    case userPreludeFallback(URL, String)

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:12 isUserChange")
    public var isUserChange: Bool { userChangeURL != nil }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:14 isOfficialSkin")
    public var isOfficialSkin: Bool {
        guard case let .userPrelude(url) = self, let skin = LoomScreenResolver.activeSkin?() else { return false }
        return skin.official && skin.source == url
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:19 userChangeURL")
    public var userChangeURL: URL? {
        switch self {
        case let .override(url), let .userPrelude(url): return url
        case .bundled, .skin, .rejectedOverride, .userPreludeFallback: return nil
        }
    }
}

protocol LoomPreludeLookup: AnyObject {
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:28 refuse")
    func refuse(_ id: String)
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:29 lookup")
    func lookup(id: String, bundled: Document, resolver: LoomScreenResolver, opening: Bool) -> (Document, LoomScreenOrigin)?
}

extension LoomScreenResolver {
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:33 isValidScreenId")
    public static func isValidScreenId(_ id: String) -> Bool { LoomScreenID.isValid(id) }
}

public struct LoomScreenResolver {
    #if DEBUG
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:38 developmentPrelude")
    public static var developmentPrelude: (() -> String?)?
    #endif
    public struct Skin {
        public let preludeText: LoomPreludeText?
        public let protectedPreludeText: LoomPreludeText?
        public let source: URL
        public let isLocked: (String) -> Bool
        public let isProtected: (String) -> Bool
        public let replacement: (String) -> Document?
        public let failed: (String) -> Bool
        public let official: Bool

        public init(prelude: String?, protectedPrelude: String? = nil, source: URL, isLocked: @escaping (String) -> Bool,
                    isProtected: @escaping (String) -> Bool = { _ in false }, replacement: @escaping (String) -> Document?, failed: @escaping (String) -> Bool,
                    official: Bool = false) {
            self.init(preludeText: prelude.map(LoomPreludeText.init), protectedPreludeText: protectedPrelude.map(LoomPreludeText.init), source: source,
                      isLocked: isLocked, isProtected: isProtected, replacement: replacement, failed: failed, official: official)
        }

        public init(preludeText: LoomPreludeText?, protectedPreludeText: LoomPreludeText? = nil, source: URL, isLocked: @escaping (String) -> Bool,
                    isProtected: @escaping (String) -> Bool = { _ in false }, replacement: @escaping (String) -> Document?, failed: @escaping (String) -> Bool,
                    official: Bool = false) {
            self.official = official
            self.preludeText = preludeText
            self.protectedPreludeText = protectedPreludeText
            self.source = source
            self.isLocked = isLocked
            self.isProtected = isProtected
            self.replacement = replacement
            self.failed = failed
        }

        public var prelude: String? { preludeText?.text }

        public var protectedPrelude: String? { protectedPreludeText?.text }

        public func keepsSensitiveActions(_ id: String) -> Bool { official }

        public func takesOnlyProtectedComponents(_ id: String) -> Bool {
            isLocked(id) || isProtected(id) || LoomScreenResolver.lockedScreen?(id) == true
        }

        public func prelude(for id: String, base: String) -> String? {
            takesOnlyProtectedComponents(id) ? protectedPrelude : base
        }

        func preludeText(for id: String) -> (text: LoomPreludeText, protected: Bool)? {
            if takesOnlyProtectedComponents(id) { return protectedPreludeText.map { ($0, true) } }
            return preludeText.map { ($0, false) }
        }
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:90 activeSkin")
    public static var activeSkin: (() -> Skin?)?
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:91 lockedScreen")
    public static var lockedScreen: ((String) -> Bool)? {
        get { LoomSourceCatalog.lockedScreen }
        set { LoomSourceCatalog.lockedScreen = newValue }
    }
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:95 versioning")
    public static var versioning: LoomOverrideVersioning?

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:97 directory")
    public var directory: URL?
    private var loadPrelude: () -> String?
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:99 prelude")
    public var prelude: String? {
        get { loadPrelude() }
        set { loadPrelude = { newValue } }
    }
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:103 libraries")
    public var libraries: LoomLibraries = .standard
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:104 signer")
    public var signer: LoomOverrideSigner?
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:105 requireSignatures")
    public var requireSignatures = false
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:106 overrideTrust")
    public var overrideTrust: LoomTrust = .user
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:107 grantsAppAccess")
    public var grantsAppAccess = false
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:108 cache")
    public var cache: LoomOverrideCompileCache?
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:109 preludeLookup")
    var preludeLookup: LoomPreludeLookup?
    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:110 baselineSource")
    public var baselineSource: ((String) -> URL?)?

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:112 documentTrust")
    public var documentTrust: LoomTrust { grantsAppAccess ? .app : overrideTrust }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:114 refusesSensitive")
    public var refusesSensitive: Bool { overrideTrust != .app }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:116 overrideLibraries")
    public var overrideLibraries: LoomLibraries { refusesSensitive ? libraries.refusingSensitive() : libraries }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:118 init")
    public init(directory: URL?, prelude: @autoclosure @escaping () -> String?, signer: LoomOverrideSigner? = nil, requireSignatures: Bool = false) {
        self.directory = directory
        self.loadPrelude = prelude
        self.signer = signer
        self.requireSignatures = requireSignatures
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:125 isLocked")
    public func isLocked(_ id: String) -> Bool {
        guard overrideTrust != .app else { return false }
        return LoomScreenResolver.lockedScreen?(id) == true || moduleLock(id) != nil
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:130 overrideURL")
    public func overrideURL(id: String) -> URL? {
        guard let dir = directory, LoomScreenResolver.isValidScreenId(id), !isLocked(id) else { return nil }
        for ext in ["loom", "loomb"] {
            let url = dir.appendingPathComponent("\(id).\(ext)")
            if FileManager.default.fileExists(atPath: url.path) { return url }
        }
        return nil
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:139 componentsURL")
    public var componentsURL: URL? { directory?.appendingPathComponent("components.loom") }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:141 basePrelude")
    public var basePrelude: String? {
        #if DEBUG
        return overrideTrust == .app ? Self.developmentPrelude?() ?? prelude : prelude
        #else
        return prelude
        #endif
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:149 effectivePrelude")
    public var effectivePrelude: String? {
        userComponents()?.prelude ?? basePrelude
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:153 userComponents")
    public func userComponents() -> (url: URL, source: String, prelude: String)? {
        guard let url = componentsURL, let source = try? componentsSource(url) else { return nil }
        return (url, source, [basePrelude, source].compactMap { $0 }.joined(separator: "\n"))
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:158 componentsProblem")
    public var componentsProblem: String? {
        guard let url = componentsURL, (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil else { return nil }
        do {
            _ = try componentsSource(url)
            return nil
        } catch {
            return "\(error)"
        }
    }

    private func componentsSource(_ url: URL) throws -> String {
        let data = try readSource(url)
        if let problem = rejection(of: url, data: data) { throw LoomOverrideError(problem) }
        return try LoomFile.source(data, fileName: url.lastPathComponent)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:174 signatureURL")
    public static func signatureURL(_ url: URL) -> URL { url.appendingPathExtension("sig") }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:176 signature")
    public func signature(of url: URL, data: Data) -> LoomOverrideSignature {
        guard let sidecar = try? Data(contentsOf: LoomScreenResolver.signatureURL(url)) else { return .unsigned }
        guard let signer = signer else { return .noKey }
        return signer.verify(fileName: url.lastPathComponent, data: data, sidecar: sidecar)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:182 signature")
    public func signature(of url: URL) -> LoomOverrideSignature {
        guard let data = try? Data(contentsOf: url) else { return .unsigned }
        return signature(of: url, data: data)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:187 rejection")
    public func rejection(of url: URL, data: Data) -> String? {
        guard LoomFile.canOpen(fileName: url.lastPathComponent) else { return "only .loom source files are accepted" }
        guard requireSignatures else { return nil }
        switch signature(of: url, data: data) {
        case .signed: return nil
        case .unsigned: return "not signed"
        case .mismatch: return "signature does not match"
        case .noKey: return "no signing key"
        }
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:198 writeOverride")
    public func writeOverride(id: String, source: String, request: String = "", baseSource: String? = nil, state: LoomOverrideRecord.State = .current) throws {
        guard let dir = directory, LoomScreenResolver.isValidScreenId(id) else { throw LoomOverrideError("bad screen id") }
        guard !isLocked(id) else { throw LoomOverrideError("\(id) is a locked screen and can't be changed") }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = Data(source.utf8)
        let record = tracksVersions ? makeRecord(id: id, source: source, data: data, request: request, baseSource: baseSource, state: state) : nil
        let metadata = try record?.encoded()
        try write(data, to: dir.appendingPathComponent("\(id).loom"))
        remove(dir.appendingPathComponent("\(id).loomb"))
        if let metadata {
            try write(metadata, to: recordURL(id: id))
        } else {
            remove(recordURL(id: id))
        }
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:214 tracksVersions")
    public var tracksVersions: Bool {
        overrideTrust != .app && LoomScreenResolver.versioning != nil
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:218 currentBase")
    public func currentBase(id: String) -> LoomOverrideBase? {
        guard overrideTrust != .app else { return nil }
        return LoomScreenResolver.versioning?.base(id: id)
    }

    private func makeRecord(id: String, source: String, data: Data, request: String, baseSource: String?, state: LoomOverrideRecord.State = .current) -> LoomOverrideRecord {
        let now = Date()
        let previous = record(id: id)
        let diff = baseSource.flatMap { LoomTextMerge.unifiedDiff(from: $0, to: source, name: id + ".loom") } ?? ""
        return LoomOverrideRecord(id: id, base: currentBase(id: id), baseSource: baseSource.map { LoomOverrideRecord.sha256($0) } ?? "",
                                  source: LoomOverrideRecord.sha256(data), request: LoomOverrideRecord.joinRequests(previous?.request ?? "", request),
                                  diff: diff, created: previous?.created ?? now, updated: now, state: state)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:232 recordURL")
    public func recordURL(id: String) -> URL {
        (directory ?? URL(fileURLWithPath: "/nonexistent")).appendingPathComponent("\(id).loom.\(LoomOverrideRecord.fileExtension)")
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:236 record")
    public func record(id: String) -> LoomOverrideRecord? {
        guard directory != nil, LoomScreenResolver.isValidScreenId(id) else { return nil }
        let url = recordURL(id: id)
        guard let info = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]), info.isRegularFile == true,
              let size = info.fileSize, size <= LoomOverrideRecord.maxBytes, let data = try? Data(contentsOf: url) else { return nil }
        if requireSignatures, signature(of: url, data: data) != .signed { return nil }
        guard let record = try? LoomOverrideRecord(data: data), record.id == id else { return nil }
        return record
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:246 writeRecord")
    public func writeRecord(_ record: LoomOverrideRecord) throws {
        guard let dir = directory, LoomScreenResolver.isValidScreenId(record.id) else { throw LoomOverrideError("bad screen id") }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try write(try record.encoded(), to: recordURL(id: record.id))
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:252 outdatedPrefix")
    public static let outdatedPrefix = "outdated: "

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:254 isOutdated")
    public static func isOutdated(_ origin: LoomScreenOrigin) -> Bool {
        guard case let .rejectedOverride(_, reason) = origin else { return false }
        return reason.hasPrefix(outdatedPrefix)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:259 versionProblem")
    public func versionProblem(id: String, data: Data) -> String? {
        guard let current = currentBase(id: id) else { return nil }
        let prefix = LoomScreenResolver.outdatedPrefix
        guard let record = record(id: id) else { return prefix + "the change has no version record, so its base is unknown" }
        guard record.source == LoomOverrideRecord.sha256(data) else { return prefix + "the change record belongs to another copy of the screen" }
        guard record.state.isActive else { return prefix + "the change is waiting to be redone (\(record.state.rawValue))" }
        guard let base = record.base else { return prefix + "the change was made against an unknown base" }
        guard base.isSameScreen(as: current) else { return prefix + "the change was made for \(base.summary); the screen is now \(current.summary)" }
        return nil
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:270 activeOverrideSource")
    public func activeOverrideSource(id: String) -> String? {
        guard let url = overrideURL(id: id), url.pathExtension == "loom", let data = try? readSource(url),
              rejection(of: url, data: data) == nil, versionProblem(id: id, data: data) == nil else { return nil }
        return try? LoomFile.source(data, fileName: url.lastPathComponent)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:276 validate")
    public func validate(id: String, source: String, bundled: Document) -> String? {
        if let problem = changeRefusal(id: id, bundled: bundled) { return problem }
        do {
            let libraries = overrideLibraries
            let candidate = try compileOverrideSource(id: id, source: source, prelude: effectivePrelude, libraries: libraries)
            if let problem = libraries.violation(candidate, trust: documentTrust) { return problem }
            return LoomScreenResolver.contractViolation(candidate, against: bundled)
        } catch {
            return "\(error)"
        }
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:288 changeRefusal")
    public func changeRefusal(id: String, bundled: Document?) -> String? {
        if isLocked(id) { return "\(id) is a locked screen and can't be changed" }
        if overrideTrust != .app, bundled?.meta["sensitive"]?.isTruthy == true { return "\(id) is a sensitive screen and can't be changed" }
        return nil
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:294 skinRefusal")
    public func skinRefusal(id: String, bundled: Document?, skin: Skin) -> String? {
        if moduleLock(id) != nil { return "\(id) is a locked module and can't be changed" }
        if bundled?.meta["sensitive"]?.isTruthy == true { return "\(id) is a sensitive screen and never takes a skin" }
        if skin.failed(id) { return "\(id) failed in the skin" }
        if skin.takesOnlyProtectedComponents(id), skin.protectedPreludeText == nil {
            return "\(id) takes only the protected components of an official skin"
        }
        return nil
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:304 writeOverride")
    public func writeOverride(id: String, binary: Data) throws {
        throw LoomOverrideError("only .loom source files are accepted")
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:308 removeOverride")
    public func removeOverride(id: String) throws {
        guard let dir = directory, LoomScreenResolver.isValidScreenId(id) else { throw LoomOverrideError("bad screen id") }
        for ext in ["loom", "loomb"] { remove(dir.appendingPathComponent("\(id).\(ext)")) }
        remove(recordURL(id: id))
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:314 writeComponents")
    public func writeComponents(_ source: String) throws {
        guard let dir = directory, let url = componentsURL else { throw LoomOverrideError("no override folder") }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try write(Data(source.utf8), to: url)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:320 removeComponents")
    public func removeComponents() throws {
        guard let url = componentsURL else { throw LoomOverrideError("no override folder") }
        remove(url)
    }

    private func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: LoomScreenResolver.signatureURL(url))
    }

    private func write(_ data: Data, to url: URL) throws {
        let signature = signer?.signature(fileName: url.lastPathComponent, data: data)
        if signature == nil && requireSignatures { throw LoomOverrideError("no signing key") }
        try data.write(to: url, options: .atomic)
        let sidecar = LoomScreenResolver.signatureURL(url)
        if let signature = signature {
            try LoomOverrideSigner.encode(signature).write(to: sidecar, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: sidecar)
        }
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:342 compile")
    public func compile(_ source: String) throws -> Document {
        try LoomCompilation.document(source, prelude: effectivePrelude, libraries: overrideLibraries, trust: documentTrust)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:346 baselineModules")
    public func baselineModules(for id: String, bundledURL: URL?) -> LoomModuleResolver? {
        if let modules = Self.versioning?.baselineModules { return modules(id) }
        let catalog = Self.sources
        let url = bundledURL ?? catalog?.url(of: id) ?? baselineSource?(id)
        return url.map { LoomModules.fileResolver(root: $0.deletingLastPathComponent(), validate: catalog?.validate) }
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:353 baselineText")
    public func baselineText(for id: String, bundledURL: URL) throws -> String {
        guard let modules = baselineModules(for: id, bundledURL: bundledURL) else { throw LoomOverrideError("no baseline source for \(id)") }
        return try modules(bundledURL.lastPathComponent, nil).text
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:358 overrideModuleResolver")
    public var overrideModuleResolver: LoomModuleResolver? {
        overrideModuleResolver(for: nil)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:362 overrideModuleResolver")
    public func overrideModuleResolver(for id: String?, bundledURL: URL? = nil) -> LoomModuleResolver? {
        let baseline = id.flatMap { baselineModules(for: $0, bundledURL: bundledURL) }
        guard let directory else { return baseline }
        let catalog = Self.sources
        let active = activeModuleOverrides()
        return LoomModules.fileResolver(root: directory, fallback: baseline, useLocal: { relative in
            guard id != nil, let catalog, !relative.contains("/"), relative.hasSuffix(".loom") else { return true }
            let module = String(relative.dropLast(".loom".count))
            return catalog.url(of: module) == nil || active[module] != nil
        }) { url, data in
            if let problem = rejection(of: url, data: data) { throw LoomOverrideError(problem) }
        }
    }

    private func compileOverrideSource(id: String, source: String, prelude: String?, libraries: LoomLibraries, cache: LoomOverrideCompileCache? = nil) throws -> Document {
        let modules = LoomCompilation.mayImportModules(source) ? overrideModuleResolver(for: id) : nil
        let sourceID = directory?.appendingPathComponent(id + ".loom").resolvedFile.path
        let compile = { (modules: LoomModuleResolver?) in
            return try LoomCompilation.document(source, prelude: prelude, libraries: libraries, trust: documentTrust, modules: modules, sourceID: sourceID)
        }
        guard let cache else { return try compile(modules) }
        return try cache.document(id: id, source: Data(source.utf8), prelude: prelude, trust: documentTrust, refusesSensitive: refusesSensitive,
                                  libraries: libraries.libraries, sourceID: sourceID, modules: modules, compile: compile)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:387 compileOverride")
    public func compileOverride(id: String, data: Data) throws -> Document {
        try compileOverrideSource(id: id, source: LoomFile.source(data, fileName: id + ".loom"), prelude: effectivePrelude, libraries: overrideLibraries, cache: cache)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:391 warm")
    public func warm(id: String) {
        guard let url = overrideURL(id: id), url.pathExtension == "loom", let data = try? readSource(url), rejection(of: url, data: data) == nil,
              versionProblem(id: id, data: data) == nil else { return }
        _ = try? compileOverride(id: id, data: data)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:397 readSource")
    func readSource(_ url: URL) throws -> Data {
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard info.isRegularFile == true, let size = info.fileSize, size <= LoomRuntimeLimits.sourceBytes else {
            throw LoomOverrideError("expected a regular Loom source file of at most 1 MiB")
        }
        if #available(macOS 10.15.4, *) {
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            return try file.read(upToCount: LoomRuntimeLimits.sourceBytes + 1) ?? Data()
        }
        return try Data(contentsOf: url)
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:410 contractViolation")
    public static func contractViolation(_ candidate: Document, against bundled: Document) -> String? {
        let names = Set(candidate.state.map { $0.name })
        let missing = bundled.state.map { $0.name }.filter { !names.contains($0) }
        return missing.isEmpty ? nil : "missing state: " + missing.joined(separator: ", ")
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:416 resolve")
    public func resolve(id: String, bundled source: String) throws -> (Document, LoomScreenOrigin) {
        resolve(id: id, bundled: try compile(source))
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:420 resolve")
    public func resolve(id: String, bundled: Document, opening: Bool = false) -> (Document, LoomScreenOrigin) {
        var result = resolvePage(id: id, bundled: bundled, opening: opening)
        result.0.pageID = id
        return result
    }

    private func resolvePage(id: String, bundled: Document, opening: Bool) -> (Document, LoomScreenOrigin) {
        if overrideTrust != .app, bundled.meta["sensitive"]?.isTruthy == true {
            preludeLookup?.refuse(id)
            return (bundled, .bundled)
        }
        guard let url = overrideURL(id: id) else {
            if let changed = moduleOverridden(id: id, bundled: bundled) { return changed }
            if let skin = Self.activeSkin?() {
                guard skinRefusal(id: id, bundled: bundled, skin: skin) == nil else { return (bundled, .bundled) }
                if !skin.takesOnlyProtectedComponents(id), var candidate = skin.replacement(id) {
                    guard LoomScreenContract(bundled).accepts(LoomScreenContract(candidate)) else { return (bundled, .bundled) }
                    candidate.meta = bundled.meta
                    candidate.title = bundled.title
                    return (candidate, .skin)
                }
            }
            return preludeLookup?.lookup(id: id, bundled: bundled, resolver: self, opening: opening) ?? (bundled, .bundled)
        }
        guard LoomFile.canOpen(fileName: url.lastPathComponent) else {
            return (bundled, .rejectedOverride(url, "only .loom source files are accepted"))
        }
        return checked(url, against: bundled) {
            let data = try readSource(url)
            if let problem = rejection(of: url, data: data) ?? versionProblem(id: id, data: data) { throw LoomOverrideError(problem) }
            return try compileOverride(id: id, data: data)
        }
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:454 checked")
    func checked(_ url: URL, against bundled: Document, _ compile: () throws -> Document) -> (Document, LoomScreenOrigin) {
        do {
            let candidate = try compile()
            if let problem = overrideLibraries.violation(candidate, trust: documentTrust) ?? LoomScreenResolver.contractViolation(candidate, against: bundled) {
                return (bundled, .rejectedOverride(url, problem))
            }
            return (candidate, .override(url))
        } catch {
            return (bundled, .rejectedOverride(url, "\(error)"))
        }
    }

    @available(*, deprecated, message: "DOCREAD ScreenResolver.swift:466 exportDefault")
    public func exportDefault(id: String, source: String) {
        guard let dir = directory else { return }
        let url = dir.appendingPathComponent("\(id).default.loom")
        let data = Data(source.utf8)
        guard FileManager.default.contents(atPath: url.path) != data else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
