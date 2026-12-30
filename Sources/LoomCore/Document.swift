import CLoomBridge
import LoomBridge
import Foundation
import LoomGeometry

public enum NodeKind: UInt8, CaseIterable {
    case vstack = 0
    case hstack = 1
    case zstack = 2
    case text = 3
    case image = 4
    case spacer = 5
    case divider = 6
    case button = 7
    case toggle = 8
    case textField = 9
    case slider = 10
    case progress = 11
    case scroll = 12
    case list = 13
    case grid = 14
    case conditional = 15
    case forEach = 16
    case rect = 17
    case circle = 18
    case group = 19
    case wrap = 20
    case spinner = 21
    case stepSlider = 22
    case media = 23
    case scene3D = 24
    case particles = 25
    case segments = 26
    case fits = 27
    case bind = 28
    case svg = 29
    case hscroll = 30
    case radialProgress = 31
    case infiniteProgress = 32
    case hlist = 33
    case voiceBlob = 34
    case pieChart = 35
    case searchField = 36
    case tokenField = 37
    case fireTimer = 38
    case timePicker = 39
    case colorPicker = 41
    case codeField = 42
    case chart = 43
    case chartPreview = 44
    case chartLegend = 45
    case keyEntry = 47
    case glassWave = 48

    @available(*, deprecated, message: "DOCREAD Document.swift:55 named")
    public static func named(_ name: String) -> NodeKind? {
        NodeKind(rawValue: loom_style_node(name, name.utf8.count))
    }

    private static let kinds = (UInt8.min...UInt8.max).map(loom_style_kind_flags)
    @available(*, deprecated, message: "DOCREAD Document.swift:60 traits")
    var traits: UInt16 { Self.kinds[Int(rawValue)] }
    @available(*, deprecated, message: "DOCREAD Document.swift:61 laysOutRow")
    var laysOutRow: Bool { traits & 512 != 0 }
    @available(*, deprecated, message: "DOCREAD Document.swift:62 hasCursor")
    var hasCursor: Bool { traits & 4096 != 0 }
    @available(*, deprecated, message: "DOCREAD Document.swift:63 isKeyField")
    var isKeyField: Bool { traits & 256 != 0 }
    @available(*, deprecated, message: "DOCREAD Document.swift:64 mirrorsControl")
    var mirrorsControl: Bool { traits & 128 != 0 }
    @available(*, deprecated, message: "DOCREAD Document.swift:65 isTransparent")
    public var isTransparent: Bool { traits & 1 != 0 }
    @available(*, deprecated, message: "DOCREAD Document.swift:66 isFieldInput")
    public var isFieldInput: Bool { traits & 2 != 0 }
    @available(*, deprecated, message: "DOCREAD Document.swift:67 isScroll")
    public var isScroll: Bool { traits & 4 != 0 }
}

public enum PropKey: UInt16, CaseIterable {
    case text = 0
    case spacing = 1
    case align = 2
    case padding = 3
    case paddingH = 4
    case paddingV = 5
    case paddingTop = 6
    case paddingBottom = 7
    case paddingLeading = 8
    case paddingTrailing = 9
    case width = 10
    case height = 11
    case minWidth = 12
    case maxWidth = 13
    case minHeight = 14
    case maxHeight = 15
    case grow = 16
    case background = 17
    case foreground = 18
    case cornerRadius = 19
    case borderColor = 20
    case borderWidth = 21
    case opacity = 22
    case shadow = 23
    case font = 24
    case fontSize = 25
    case fontWeight = 26
    case lineLimit = 27
    case textAlign = 28
    case image = 29
    case value = 30
    case minValue = 31
    case maxValue = 32
    case placeholder = 33
    case columns = 34
    case onTap = 35
    case onChange = 36
    case binding = 37
    case condition = 38
    case items = 39
    case key = 40
    case hidden = 41
    case clip = 42
    case animation = 43
    case offsetX = 44
    case offsetY = 45
    case scale = 46
    case rotation = 47
    case id = 48
    case accessibilityLabel = 49
    case tint = 50
    case transition = 51
    case aspect = 52
    case monospaced = 53
    case strikethrough = 54
    case underline = 55
    case selectable = 56
    case priority = 57
    case disabled = 58
    case pressColor = 59
    case justify = 60
    case onMenu = 61
    case tapOnPress = 62
    case secure = 63
    case limit = 64
    case steps = 65
    case markers = 66
    case markdown = 67
    case onLink = 68
    case accessibilityRole = 69
    case accessibilityValue = 70
    case accessibilityHelp = 71
    case keyframes = 72
    case matchedGeometry = 73
    case onDrag = 74
    case gradient = 75
    case shadowStyle = 76
    case blur = 77
    case rotation3D = 78
    case mask = 79
    case pathData = 80
    case pressScale = 81
    case particles = 82
    case replicate = 83
    case transform = 84
    case anchor = 85
    case blend = 86
    case backdrop = 87
    case stroke = 88
    case dash = 89
    case lineCap = 90
    case lineJoin = 91
    case fillRule = 92
    case speed = 93
    case timeOffset = 94
    case beginTime = 95
    case scrub = 96
    case maskContent = 97
    case compact = 98
    case pixelCenter = 99
    case margin = 100
    case marginH = 101
    case marginV = 102
    case marginTop = 103
    case marginBottom = 104
    case marginLeading = 105
    case marginTrailing = 106
    case lineHeight = 107
    case lineHeightPoints = 108
    case corners = 109
    case borderSides = 110
    case alignSelf = 111
    case svg = 112
    case rasterize = 113
    case onMove = 114
    case hoverColor = 115
    case pressOpacity = 116
    case onLongPress = 117
    case progress = 118
    case lineWidth = 119
    case twist = 120
    case clockwise = 121
    case cancelIcon = 122
    case iconOffset = 123
    case inset = 124
    case spans = 125
    case contentMode = 126
    case crossfade = 127
    case step = 128
    case accessibilityAction = 129
    case onAccessibilityAction = 130
    case counter = 131
    case counterCount = 132
    case counterKerned = 133
    case counterReversed = 134
    case shader = 135
    case sticky = 136
    case reveal = 137
    case onReveal = 138
    case truncation = 139
    case checkmark = 140
    case cutout = 141
    case badge = 142
    case animated = 143
    case force = 144
    case smoothFonts = 145
    case scaleX = 146
    case scaleY = 147
    case colorAnimation = 148
    case contentTransition = 149
    case hardEdges = 150
    case placeholderLines = 151
    case physics = 152
    case body = 153
    case offTint = 154
    case disabledTint = 155
    case rich = 156
    case onSwipe = 157
    case blobs = 158
    case joint = 159
    case onHover = 160
    case allow = 161
    case scene3d = 162
    case node3d = 163
    case preventsCapture = 164
    case panel3d = 165
    case prefix = 166
    case onRemove = 167
    case hold = 168
    case linear = 169
    case playback = 170
    case onScrub = 171
    case fontDesign = 172
    case roll = 173
    case zIndex = 174
    case suffix = 175
    case moveDisabled = 176
    case hoverImage = 177
    case pressImage = 178
    case hoverTint = 179
    case pressTint = 180
    case cursor = 181
    case backface = 182
    case cube = 183
    case onDrop = 184
    case onDropHover = 185
    case dropKinds = 186
    case ceilShares = 187
    case vertical = 188
    case tooltip = 189
    case pager = 192
    case position = 193
    case onPage = 194
    case rowSpacing = 195
    case minCellWidth = 196
    case cellHeight = 197
    case section = 198
    case glassGroup = 199
    case onDoubleTap = 200
    case aboveNatives = 201
    case knob = 202
    case origin = 203
    case onFocus = 204
    case loading = 205
    case chartType = 206
    case series = 207
    case axisX = 208
    case chartRange = 209
    case chartVisible = 210
    case chartOptions = 211
    case onZoom = 212
    case onZoomOut = 213
    case strikeStyle = 215
    case firstLineIndent = 216
    case loadMore = 217
    case accessibilitySelected = 218
    case game = 219
    case sound = 220
    case audio = 221
    case accessibilityUnclippedFrame = 222
    case onAccessibilityPress = 223
    case overlapping = 224
    case elastic = 225
    case hitThrough = 226
    case stripWheel = 227
    case scrollBinding = 228
    case geometryBinding = 229
    case menuPoint = 230
    case tapPoint = 231
    case onMagnify = 232
    case onRotate = 233
    case onPress = 234
    case onScroll = 235
    case scrollIndicators = 236
    case belowNatives = 237
    case yieldsToControls = 238
    case takesFocus = 239
    case controlled = 240
    case secretField = 241
    case blocksPaging = 242
    case swallowsScroll = 243
    case secretText = 244
    case contentInsets = 245
    case scrollerInsets = 246
    case onLook = 247
    case bendsBottom = 248

    case alphaMorphology = 249

    case pointerTransform = 250

    case sampling = 251
    case pixelSnap = 252
    case dragThreshold = 253
    case focusable = 254
    case onAccessibilityAdjust = 255

    case fontFeatures = 256

    case layoutDirection = 257
    case flipsForRightToLeft = 258

    case busy = 259

    case fit = 260

    case glassSize = 261

    case alignsOverflow = 262

    case onTextAction = 263

    case snapshotSource = 264
    case alongPath = 265
    case longPressDelay = 266

    case onAppear = 267
    case onDisappear = 268

    case embedState = 269

    case symbol = 270
    case kerning = 271
    case glyphRange = 272

    case flightSource = 273
    case flightTarget = 274
    case onFlight = 275

    case changeOf = 276
    case onChangeOf = 277

    case hitShape = 278
    case glassWave = 279
    case holdsFirst = 280
    case grayscale = 281
    case renderingMode = 282
    case greyTint = 283
    case windowPointerPress = 284
    case caretColor = 285
    case secretFormat = 286
    case morphRadius = 287
    case ripple = 288

    case hoverPoint = 289
    case rowHeight = 290
    case contentType = 291
    case rowPin = 292
    case scrollPath = 293

    @available(*, deprecated, message: "DOCREAD Document.swift:381 named")
    public static func named(_ name: String) -> PropKey? {
        PropKey(rawValue: loom_style_property(name, name.utf8.count))
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:385 valueTagBits")
    static let valueTagBits: UInt8 = 2
    @available(*, deprecated, message: "DOCREAD Document.swift:386 valueTagMask")
    static let valueTagMask: UInt8 = (1 << valueTagBits) - 1
    @available(*, deprecated, message: "DOCREAD Document.swift:387 encodableCount")
    static let encodableCount = 1 << (16 - Int(valueTagBits))

    @available(*, deprecated, message: "DOCREAD Document.swift:389 aliases")
    public static let aliases: [String: PropKey] = {
        guard let bytes = try? loom_property_aliases(0, [0], 0).bytes() else { return [:] }
        var reader = LoomRustReader(bytes)
        guard let pairs: [(String, PropKey)] = reader.items(minimum: 8, { r in
            guard let name = r.text(), let id = r.count(), let raw = UInt16(exactly: id), let key = PropKey(rawValue: raw) else { return nil }
            return (name, key)
        }), reader.isAtEnd else { return [:] }
        return Dictionary(pairs, uniquingKeysWith: { _, last in last })
    }()

    @available(*, deprecated, message: "DOCREAD Document.swift:399 flags")
    static let flags = (0...(PropKey.allCases.map(\.rawValue).max() ?? 0)).map(loom_style_property_flags)
    @available(*, deprecated, message: "DOCREAD Document.swift:400 isInternal")
    public var isInternal: Bool { Self.flags[Int(rawValue)] & 1 != 0 }
    @available(*, deprecated, message: "DOCREAD Document.swift:401 affectsLayout")
    public var affectsLayout: Bool { Self.flags[Int(rawValue)] & 4 != 0 }
}

public enum PropValue: Hashable {
    case constant(Value)
    case expr(Int32)
    case binding(Int32)
    case action(Int32)
}

public struct Prop: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:412 value")
    public var value: PropValue
    @available(*, deprecated, message: "DOCREAD Document.swift:413 key")
    public var key: PropKey
    @available(*, deprecated, message: "DOCREAD Document.swift:414 init")
    public init(_ key: PropKey, _ value: PropValue) { self.key = key; self.value = value }
}

public struct NodeChildren: RandomAccessCollection, MutableCollection, RangeReplaceableCollection, Hashable, ExpressibleByArrayLiteral, CustomStringConvertible {
    @available(*, deprecated, message: "DOCREAD Document.swift:418 list")
    @usableFromInline var list: [Int32]?
    @available(*, deprecated, message: "DOCREAD Document.swift:419 base")
    @usableFromInline var base: Int32 = 0
    @available(*, deprecated, message: "DOCREAD Document.swift:420 run")
    @usableFromInline var run: UInt16 = 0

    @available(*, deprecated, message: "DOCREAD Document.swift:422 init")
    public init() {}

    @available(*, deprecated, message: "DOCREAD Document.swift:424 init")
    @inlinable public init(_ array: borrowing [Int32]) {
        guard let first = array.first else { return }
        run = loom_document_run(array, array.count)
        if run == 0 { list = copy array } else { base = first }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:430 init")
    init(list: [Int32]) { self.list = list.isEmpty ? nil : list }

    @available(*, deprecated, message: "DOCREAD Document.swift:432 init")
    init(run first: Int32, count: Int) {
        base = first
        run = UInt16(count)
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:437 init")
    public init<S: Sequence>(_ elements: S) where S.Element == Int32 {
        self.init(Array(elements))
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:441 init")
    public init(arrayLiteral elements: Int32...) {
        self.init(elements)
    }

    public typealias Index = Int
    public typealias Indices = Range<Int>

    @inline(__always)
    @available(*, deprecated, message: "DOCREAD Document.swift:449 startIndex")
    public var startIndex: Int { 0 }

    @inline(__always)
    @available(*, deprecated, message: "DOCREAD Document.swift:452 endIndex")
    public var endIndex: Int { count }

    @available(*, deprecated, message: "DOCREAD Document.swift:454 count")
    @inlinable public var count: Int { list?.count ?? Int(run) }

    @inline(__always)
    @available(*, deprecated, message: "DOCREAD Document.swift:457 isEmpty")
    public var isEmpty: Bool { count == 0 }

    @inline(__always)
    @available(*, deprecated, message: "DOCREAD Document.swift:460 index")
    public func index(after i: Int) -> Int { i + 1 }

    @inline(__always)
    @available(*, deprecated, message: "DOCREAD Document.swift:463 index")
    public func index(before i: Int) -> Int { i - 1 }

    @available(*, deprecated, message: "DOCREAD Document.swift:465 subscript")
    public subscript(position: Int) -> Int32 {
        @inline(__always) get {
            if let list { return list[position] }
            precondition(position >= 0 && position < Int(run), "Index out of range")
            return base + Int32(position)
        }
        set {
            materialize()
            list![position] = newValue
        }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:477 array")
    public var array: [Int32] {
        list ?? (0..<Int(run)).map { base + Int32($0) }
    }

    private mutating func materialize() {
        guard list == nil else { return }
        list = array
        base = 0
        run = 0
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:488 append")
    public mutating func append(_ newElement: Int32) {
        if list == nil {
            if run == 0 {
                base = newElement
                run = 1
                return
            }
            if run < UInt16.max, base &+ Int32(run) == newElement, base < Int32.max - Int32(run) {
                run += 1
                return
            }
            materialize()
        }
        list!.append(newElement)
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:504 replaceSubrange")
    public mutating func replaceSubrange<C: Collection>(_ subrange: Range<Int>, with newElements: C) where C.Element == Int32 {
        var a = array
        a.replaceSubrange(subrange, with: newElements)
        self = NodeChildren(a)
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:510 reserveCapacity")
    public mutating func reserveCapacity(_ n: Int) {}

    @available(*, deprecated, message: "DOCREAD Document.swift:512 ==")
    public static func == (a: NodeChildren, b: NodeChildren) -> Bool {
        if a.list == nil && b.list == nil { return a.run == b.run && (a.run == 0 || a.base == b.base) }
        return a.elementsEqual(b)
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:517 hash")
    public func hash(into h: inout Hasher) {
        h.combine(count)
        for c in self { h.combine(c) }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:522 description")
    public var description: String { array.description }
}

public struct Node: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:526 props")
    public var props: [Prop]
    @available(*, deprecated, message: "DOCREAD Document.swift:527 children")
    public var children: NodeChildren
    @available(*, deprecated, message: "DOCREAD Document.swift:528 kind")
    public var kind: NodeKind
    @available(*, deprecated, message: "DOCREAD Document.swift:529 locals")
    public var locals: UInt8
    @available(*, deprecated, message: "DOCREAD Document.swift:530 init")
    public init(kind: NodeKind, props: [Prop] = [], children: [Int32] = [], locals: UInt8 = 0) {
        self.kind = kind
        self.props = props
        self.children = NodeChildren(children)
        self.locals = locals
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:537 init")
    public init(kind: NodeKind, props: [Prop] = [], children: NodeChildren, locals: UInt8 = 0) {
        self.kind = kind
        self.props = props
        self.children = children
        self.locals = locals
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:544 prop")
    public func prop(_ key: PropKey) -> PropValue? {
        for p in props where p.key == key { return p.value }
        return nil
    }
}

public struct StateSlot: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:551 name")
    public var name: String
    @available(*, deprecated, message: "DOCREAD Document.swift:552 initial")
    public var initial: Value
    @available(*, deprecated, message: "DOCREAD Document.swift:553 init")
    public init(name: String, initial: Value) { self.name = name; self.initial = initial }
}

public struct LoomAwaitBranch: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:557 function")
    public let function: Int32
    @available(*, deprecated, message: "DOCREAD Document.swift:558 args")
    public let args: [Int32]

    @available(*, deprecated, message: "DOCREAD Document.swift:560 init")
    public init(function: Int32, args: [Int32]) {
        self.function = function
        self.args = args
    }
}

public enum ActionOp: Hashable {
    case set(slot: Int32, expr: Int32)
    case append(slot: Int32, expr: Int32)
    case remove(slot: Int32, index: Int32)
    case toggle(slot: Int32)
    case emit(name: String, args: [Int32])
    case setField(slot: Int32, index: Int32, field: String, expr: Int32)
    case animate(duration: Int32, ops: [ActionOp])
    case timer(kind: LoomTimerKind, key: Int32?, delay: Int32, target: LoomTimerTarget, ops: [ActionOp])
    case cancelTimer(expr: Int32)
    case ifElse(cond: Int32, then: [ActionOp], otherwise: [ActionOp])
    case host(function: Int32, args: [Int32])
    case bind(expr: Int32)
    case setLocal(index: Int32, expr: Int32)
    case setIndex(slot: Int32, index: Int32, expr: Int32)
    indirect case awaitHost(function: Int32, args: [Int32], timeout: Int32, resultLocal: Int32, resume: Int32, catchLocal: Int32, onError: Int32)
    case awaitGroup(race: Bool, branches: [LoomAwaitBranch], timeout: Int32, resultLocal: Int32, resume: Int32, catchLocal: Int32, onError: Int32)
    case jump(action: Int32)

    @available(*, deprecated, message: "DOCREAD Document.swift:585 wireTag")
    @inline(__always) var wireTag: UInt8 {
        switch self {
        case .set: return 0
        case .append: return 1
        case .remove: return 2
        case .toggle: return 3
        case .emit: return 4
        case .setField: return 5
        case .animate: return 6
        case .ifElse: return 7
        case .host: return 8
        case .bind: return 9
        case .setLocal: return 10
        case .setIndex: return 11
        case .timer: return 12
        case .cancelTimer: return 13
        case .awaitHost: return 14
        case .jump: return 15
        case .awaitGroup: return 16
        }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:607 writtenSlot")
    package var writtenSlot: Int32? {
        switch self {
        case let .set(slot, _), let .append(slot, _), let .remove(slot, _), let .toggle(slot), let .setField(slot, _, _, _), let .setIndex(slot, _, _): return slot
        default: return nil
        }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:614 visit")
    package func visit(_ body: (ActionOp) -> Void) {
        body(self)
        switch self {
        case let .animate(_, ops), let .timer(_, _, _, _, ops): for op in ops { op.visit(body) }
        case let .ifElse(_, left, right):
            for op in left { op.visit(body) }
            for op in right { op.visit(body) }
        default: break
        }
    }
}

public struct Handler: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:627 name")
    public var name: String
    @available(*, deprecated, message: "DOCREAD Document.swift:628 parameters")
    public var parameters: Int
    @available(*, deprecated, message: "DOCREAD Document.swift:629 action")
    public var action: Int32
    @available(*, deprecated, message: "DOCREAD Document.swift:630 arguments")
    func arguments(_ values: [Value]) -> [Value] {
        let plan = loom_handler_arguments(max(0, parameters), values.count)
        if plan.take == values.count, plan.pad == 0 { return values }
        var args = Array(values.prefix(plan.take))
        args.append(contentsOf: repeatElement(.null, count: plan.pad))
        return args
    }
    @available(*, deprecated, message: "DOCREAD Document.swift:637 init")
    public init(name: String, parameters: Int, action: Int32) {
        self.name = name
        self.parameters = parameters
        self.action = action
    }
}

public struct Source: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:645 slot")
    public var slot: Int32
    @available(*, deprecated, message: "DOCREAD Document.swift:646 function")
    public var function: Int32
    @available(*, deprecated, message: "DOCREAD Document.swift:647 args")
    public var args: [Int32]
    @available(*, deprecated, message: "DOCREAD Document.swift:648 init")
    public init(slot: Int32, function: Int32, args: [Int32]) {
        self.slot = slot
        self.function = function
        self.args = args
    }
}

public struct Action: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:656 ops")
    public var ops: [ActionOp] { didSet { wireTags = Action.tags(ops) } }
    @available(*, deprecated, message: "DOCREAD Document.swift:657 exclusive")
    public var exclusive: Bool
    private(set) var wireTags: UInt32
    @available(*, deprecated, message: "DOCREAD Document.swift:659 isAsync")
    public var isAsync: Bool { loom_document_async(exclusive, wireTags) }
    @available(*, deprecated, message: "DOCREAD Document.swift:660 usesV7")
    public var usesV7: Bool { isAsync }

    @available(*, deprecated, message: "DOCREAD Document.swift:662 init")
    public init(ops: [ActionOp], exclusive: Bool = false) {
        self.init(ops: ops, tags: Action.tags(ops))
        self.exclusive = exclusive
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:667 init")
    init(ops: [ActionOp], tags: UInt32) {
        self.ops = ops
        self.exclusive = false
        self.wireTags = tags
    }

    private static func tags(_ ops: [ActionOp]) -> UInt32 {
        var mask: UInt32 = 0
        for op in ops { op.visit { mask |= 1 << $0.wireTag } }
        return mask
    }
}

struct LoomSlotIndex: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:681 names")
    let names: [String: Int]?

    @available(*, deprecated, message: "DOCREAD Document.swift:683 init")
    init(_ state: [StateSlot]) {
        guard state.count > 12 else { names = nil; return }
        var d: [String: Int] = [:]
        d.reserveCapacity(state.count)
        for (i, s) in state.enumerated() where d[s.name] == nil { d[s.name] = i }
        names = d
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:691 ==")
    static func == (a: LoomSlotIndex, b: LoomSlotIndex) -> Bool { true }
    @available(*, deprecated, message: "DOCREAD Document.swift:692 hash")
    func hash(into h: inout Hasher) {}
}

final class LoomDocumentFacts {
    private let lock = NSLock()
    private struct Cached<T> {
        private(set) var value: T?
        private(set) var scans = 0

        mutating func get(_ find: () -> T) -> T {
            if let value { return value }
            scans += 1
            let found = find()
            value = .some(found)
            return found
        }
    }

    private var tooltips = Cached<Set<Int32>?>()
    private var used = Cached<[Bool]>()
    private var flags = Cached<[UInt8]>()
    private var secrets = Cached<Set<Int>>()

    @available(*, deprecated, message: "DOCREAD Document.swift:715 tooltipNodes")
    func tooltipNodes(_ find: () -> Set<Int32>?) -> Set<Int32>? { lock.withLock { tooltips.get(find) } }
    @available(*, deprecated, message: "DOCREAD Document.swift:716 uses")
    func uses(_ keys: [PropKey], _ find: () -> [Bool]) -> Bool {
        lock.withLock {
            let bits = used.value ?? used.get(find)
            return keys.contains { bits[Int($0.rawValue)] }
        }
    }
    @available(*, deprecated, message: "DOCREAD Document.swift:722 secretSlots")
    func secretSlots(_ find: () -> Set<Int>) -> Set<Int> { lock.withLock { secrets.get(find) } }
    @available(*, deprecated, message: "DOCREAD Document.swift:723 branches")
    func branches(_ find: () -> [UInt8]) -> [UInt8] { lock.withLock { flags.get(find) } }
    @available(*, deprecated, message: "DOCREAD Document.swift:724 tooltipScans")
    var tooltipScans: Int { lock.withLock { tooltips.scans } }
    @available(*, deprecated, message: "DOCREAD Document.swift:725 usedPropScans")
    var usedPropScans: Int { lock.withLock { used.scans } }

    private var memos: [String: Any] = [:]

    @available(*, deprecated, message: "DOCREAD Document.swift:729 memo")
    func memo<T>(_ key: String, _ make: () -> T) -> T {
        lock.lock()
        if let stored = memos[key], let known = stored as? T {
            lock.unlock()
            return known
        }
        lock.unlock()
        let made = make()
        lock.lock()
        memos[key] = made
        lock.unlock()
        return made
    }
}

struct LoomDocumentFactsBox: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:745 facts")
    let facts = LoomDocumentFacts()
    @available(*, deprecated, message: "DOCREAD Document.swift:746 bundledBytes")
    var bundledBytes: [UInt8]?
    @available(*, deprecated, message: "DOCREAD Document.swift:747 ==")
    static func == (a: LoomDocumentFactsBox, b: LoomDocumentFactsBox) -> Bool { true }
    @available(*, deprecated, message: "DOCREAD Document.swift:748 hash")
    func hash(into h: inout Hasher) {}
}

package enum LoomSwiftTrial {
    @available(*, deprecated, message: "DOCREAD Document.swift:752 rustOnly")
    package static let rustOnly = loomRustOnly
    #if DEBUG
    @available(*, deprecated, message: "DOCREAD Document.swift:754 enabled")
    package static var enabled = rustOnly || ProcessInfo.processInfo.environment["TG_LOOM_SWIFT_OFF"] == "1" && ProcessInfo.processInfo.environment["TG_RUST_UI"] != "0"
    #else
    @available(*, deprecated, message: "DOCREAD Document.swift:756 enabled")
    package static let enabled = rustOnly
    #endif
    private static let lock = NSLock()
    @available(*, deprecated, message: "DOCREAD Document.swift:759 write")
    package static func write(_ kind: String, _ page: String, _ caller: String, _ reason: String) -> String? {
        let line = [kind, page, caller, reason].map { $0.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\t", with: " ") }.joined(separator: "\t") + "\n"
        guard let path = ProcessInfo.processInfo.environment["TG_RUST_UI_LOG"] else { NSLog("[rust-ui] %@", line); return nil }
        lock.lock(); defer { lock.unlock() }
        if !FileManager.default.fileExists(atPath: path) { FileManager.default.createFile(atPath: path, contents: nil) }
        guard let file = FileHandle(forWritingAtPath: path) else { return nil }
        file.seekToEndOfFile(); file.write(Data(line.utf8)); file.closeFile()
        return path
    }
}

public struct Document: Hashable {
    @available(*, deprecated, message: "DOCREAD Document.swift:771 magic")
    public static let magic: [UInt8] = Array("LOOM".utf8)
    @available(*, deprecated, message: "DOCREAD Document.swift:772 formatVersion")
    public static let formatVersion = DecodeLimits.defaults.version

    @available(*, deprecated, message: "DOCREAD Document.swift:774 title")
    public var title: String { didSet { facts = LoomDocumentFactsBox() } }
    @available(*, deprecated, message: "DOCREAD Document.swift:775 state")
    public var state: [StateSlot] { didSet { slotIndex = LoomSlotIndex(state); facts = LoomDocumentFactsBox() } }
    private var slotIndex: LoomSlotIndex
    @available(*, deprecated, message: "DOCREAD Document.swift:777 exprs")
    public var exprs: [Expr] { didSet { facts = LoomDocumentFactsBox() } }
    @available(*, deprecated, message: "DOCREAD Document.swift:778 actions")
    public var actions: [Action] {
        didSet { hasAsyncActions = actions.contains(where: \.isAsync); facts = LoomDocumentFactsBox() }
    }
    private(set) var hasAsyncActions: Bool
    @available(*, deprecated, message: "DOCREAD Document.swift:782 nodes")
    public var nodes: [Node] { didSet { facts = LoomDocumentFactsBox() } }
    @available(*, deprecated, message: "DOCREAD Document.swift:783 root")
    public var root: Int32 { didSet { facts = LoomDocumentFactsBox() } }
    private var facts: LoomDocumentFactsBox
    @available(*, deprecated, message: "DOCREAD Document.swift:785 functions")
    public var functions: [String] { didSet { facts = LoomDocumentFactsBox() } }
    @available(*, deprecated, message: "DOCREAD Document.swift:786 handlers")
    public var handlers: [Handler] { didSet { facts = LoomDocumentFactsBox() } }
    @available(*, deprecated, message: "DOCREAD Document.swift:787 sources")
    public var sources: [Source] { didSet { facts = LoomDocumentFactsBox() } }
    @available(*, deprecated, message: "DOCREAD Document.swift:788 meta")
    public var meta: LoomRecord { didSet { facts = LoomDocumentFactsBox() } }
    @available(*, deprecated, message: "DOCREAD Document.swift:789 vectors")
    public var vectors: [LoomVector] { didSet { facts = LoomDocumentFactsBox() } }
    private var symbolSlot = LoomDebugSymbolSlot()
    @available(*, deprecated, message: "DOCREAD Document.swift:791 pageID")
    package var pageID: String {
        get { symbolSlot.pageID ?? rustSignature }
        set { symbolSlot.pageID = newValue }
    }
    @available(*, deprecated, message: "DOCREAD Document.swift:795 refused")
    package func refused(_ reason: String, _ caller: StaticString, _ id: String) {
        _ = LoomSwiftTrial.write("refused." + reason, pageID, String(describing: caller), id.isEmpty ? "-" : id)
    }
    @available(*, deprecated, message: "DOCREAD Document.swift:798 rustSignature")
    package var rustSignature: String { "\(nodes.count).\(exprs.count).\(actions.count).\(state.count).\(handlers.count)." + state.prefix(6).map(\.name).joined(separator: ",") }
    @available(*, deprecated, message: "DOCREAD Document.swift:799 symbols")
    public var symbols: LoomDebugSymbols? {
        get { symbolSlot.symbols }
        set { symbolSlot.symbols = newValue }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:804 init")
    public init(title: String = "", state: [StateSlot] = [], exprs: [Expr] = [], actions: [Action] = [], nodes: [Node] = [], root: Int32 = 0, functions: [String] = [], handlers: [Handler] = [], sources: [Source] = [], meta: LoomRecord = LoomRecord(), vectors: [LoomVector] = []) {
        self.init(title: title, state: state, linked: exprs, actions: actions, nodes: nodes, root: root, functions: functions, handlers: handlers, sources: sources, meta: meta, vectors: vectors)
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:808 init")
    init(title: String, state: [StateSlot], linked exprs: [Expr], actions: [Action], nodes: [Node], root: Int32, functions: [String], handlers: [Handler], sources: [Source], meta: LoomRecord, vectors: [LoomVector], bundledBytes: [UInt8]? = nil) {
        facts = LoomDocumentFactsBox(bundledBytes: bundledBytes)
        self.vectors = vectors
        self.sources = sources
        self.meta = meta
        self.functions = functions
        self.handlers = handlers
        self.title = title
        self.state = state
        self.slotIndex = LoomSlotIndex(state)
        self.exprs = exprs
        self.actions = actions
        self.hasAsyncActions = actions.contains(where: \.isAsync)
        self.nodes = nodes
        self.root = root
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:825 bundledBytes")
    var bundledBytes: [UInt8]? { facts.bundledBytes }
    @available(*, deprecated, message: "DOCREAD Document.swift:826 cacheIdentity")
    var cacheIdentity: LoomDocumentFacts { facts.facts }
    @available(*, deprecated, message: "DOCREAD Document.swift:827 identityToken")
    package var identityToken: AnyObject { facts.facts }

    @available(*, deprecated, message: "DOCREAD Document.swift:829 memoized")
    public func memoized<T>(_ key: String, _ make: () -> T) -> T { facts.facts.memo(key, make) }

    @available(*, deprecated, message: "DOCREAD Document.swift:831 uses")
    public func uses(_ keys: PropKey...) -> Bool {
        facts.facts.uses(keys) {
            var used = [Bool](repeating: false, count: PropKey.flags.count)
            for node in nodes { for prop in node.props { used[Int(prop.key.rawValue)] = true } }
            return used
        }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:839 usedPropScans")
    package var usedPropScans: Int { facts.facts.usedPropScans }

    @available(*, deprecated, message: "DOCREAD Document.swift:841 nodes")
    public func nodes(using keys: PropKey...) -> Set<Int32> {
        let fields = memoized("nodePropertyKeys") {
            var raw: [UInt16] = []
            raw.reserveCapacity(nodes.count * 4)
            for node in nodes {
                for p in node.props { raw.append(p.key.rawValue) }
                raw.append(.max)
            }
            return raw
        }
        var ids = [Int32](repeating: 0, count: nodes.count)
        let count = loom_document_matching(fields, fields.count, keys.map(\.rawValue), keys.count, &ids, ids.count)
        return Set(ids.prefix(count))
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:856 tooltipNodes")
    package var tooltipNodes: Set<Int32>? {
        let flags = uses(.tooltip) ? branchFlags : []
        return facts.facts.tooltipNodes {
            let found = Set(flags.indices.lazy.filter { flags[$0] & 1 != 0 }.map(Int32.init))
            return found.isEmpty ? nil : found
        }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:864 tooltipNodeScans")
    package var tooltipNodeScans: Int { facts.facts.tooltipScans }

    @available(*, deprecated, message: "DOCREAD Document.swift:866 hasAppearanceHandlers")
    package var hasAppearanceHandlers: Bool { uses(.onAppear, .onDisappear) }

    @available(*, deprecated, message: "DOCREAD Document.swift:868 hasRowPins")
    package var hasRowPins: Bool { uses(.rowPin) }

    @available(*, deprecated, message: "DOCREAD Document.swift:870 hasScrollPaths")
    package var hasScrollPaths: Bool { uses(.scrollPath) }

    @available(*, deprecated, message: "DOCREAD Document.swift:872 hasFlightTargets")
    public var hasFlightTargets: Bool { uses(.flightTarget) }

    @available(*, deprecated, message: "DOCREAD Document.swift:874 usesFractionalFrames")
    public var usesFractionalFrames: Bool { meta["pixelSnap"] != nil }

    @available(*, deprecated, message: "DOCREAD Document.swift:876 branchFlags")
    var branchFlags: [UInt8] {
        facts.facts.branches {
            var input = [root]
            input.reserveCapacity(1 + nodes.count * 6)
            for node in nodes {
                input.append(Int32(node.kind.rawValue))
                input.append(Int32(node.props.count))
                for p in node.props { input.append(Int32(p.key.rawValue)) }
                input.append(Int32(node.children.count))
                input.append(contentsOf: node.children)
            }
            var output = [UInt8](repeating: 0, count: nodes.count)
            guard !output.isEmpty, loom_document_branches(input, input.count, &output, output.count) == LOOM_BRIDGE_DONE else { return [] }
            return output
        }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:893 handlesAppearance")
    package func handlesAppearance(under list: Int32) -> Bool {
        let flags = branchFlags
        return flags.indices.contains(Int(list)) && flags[Int(list)] & 2 != 0
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:898 slot")
    public func slot(named name: String) -> Int? {
        if let names = slotIndex.names { return names[name] }
        return state.firstIndex { $0.name == name }
    }

    @available(*, deprecated, message: "DOCREAD Document.swift:903 secretSlots")
    public var secretSlots: Set<Int> {
        facts.facts.secretSlots {
            guard !state.isEmpty, !nodes.isEmpty else { return [] }
            var input: [Int32] = []
            for node in nodes {
                input.append(Int32(node.kind.rawValue))
                input.append(Int32(node.props.count))
                for prop in node.props {
                    input.append(Int32(prop.key.rawValue))
                    switch prop.value {
                    case let .constant(v): input.append(0); input.append(v.isTruthy ? 1 : 0)
                    case let .binding(slot): input.append(1); input.append(slot)
                    default: input.append(2); input.append(0)
                    }
                }
            }
            var flags = [UInt8](repeating: 0, count: state.count)
            guard loom_document_secrets(input, input.count, &flags, flags.count) == LOOM_BRIDGE_DONE else { return Set(state.indices) }
            return Set(flags.indices.filter { flags[$0] != 0 })
        }
    }
}

extension Document {
    @available(*, deprecated, message: "DOCREAD Document.swift:927 hasKeyFields")
    public var hasKeyFields: Bool { nodes.contains { $0.kind.isKeyField } }

    @available(*, deprecated, message: "DOCREAD Document.swift:929 functionUses")
    var functionUses: [(String, LoomFunction.Kind?)]? {
        memoized("functionUses") {
            let input = Array(encoded())
            guard let bytes = try? loom_document_function_uses(0, input, input.count).bytes() else { return nil }
            var reader = LoomRustReader(bytes)
            let uses: [(String, LoomFunction.Kind?)]? = reader.items(minimum: 5) { r in
                guard let i = r.count(), functions.indices.contains(i), let raw = r.byte() else { return nil }
                let kind = LoomFunction.Kind(rawValue: raw)
                guard raw == .max || kind != nil else { return nil }
                return (functions[i], kind)
            }
            return reader.isAtEnd ? uses : nil
        }
    }

}
