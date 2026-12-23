import LoomGeometry

public struct LoomRowReach {
    public let redrawn: ClosedRange<CGFloat>
    public let created: ClosedRange<CGFloat>

    public init(redrawn: ClosedRange<CGFloat>, created: ClosedRange<CGFloat>) {
        self.redrawn = redrawn
        self.created = created
    }

    fileprivate func moved(by distance: CGFloat) -> LoomRowReach {
        LoomRowReach(redrawn: (redrawn.lowerBound + distance)...(redrawn.upperBound + distance),
                     created: (created.lowerBound + distance)...(created.upperBound + distance))
    }
}

private struct SeenRows {
    let engine: LayoutEngine
    let reach: (Element) -> LoomRowReach?
    private var ranges: [ObjectIdentifier: LoomRowReach?] = [:]

    init(_ engine: LayoutEngine, _ reach: @escaping (Element) -> LoomRowReach?) {
        self.engine = engine
        self.reach = reach
    }

    mutating func hides(_ element: Element) -> Bool {
        guard let (rows, row, content) = element.fixedHeightRow, row !== engine.shownRow,
              let index = row.locals.last?.asInt, index >= 0, index < rows.rowCount, rows.rowOffsets.count == rows.rowCount,
              let reach = range(rows) else { return false }
        let seen = content.rendered || content.renderObject != nil ? reach.redrawn : reach.created
        let top = rows.rowOffsets[index], bottom = top + rows.rowHeightList[index]
        return bottom < seen.lowerBound || top > seen.upperBound
    }

    private mutating func range(_ rows: Element) -> LoomRowReach? {
        let id = ObjectIdentifier(rows)
        if let known = ranges[id] { return known }
        let range = measuredRange(rows)
        ranges[id] = .some(range)
        return range
    }

    private func measuredRange(_ rows: Element) -> LoomRowReach? {
        guard let window = RowWindow(rows, in: .zero), !window.horizontal, window.length.isFinite, let scroll = window.scroll,
              let reach = reach(scroll) else { return nil }
        return reach.moved(by: -window.origin - window.translation)
    }
}

extension Element {
    fileprivate var fixedHeightRow: (rows: Element, row: Element, content: Element)? {
        var content: Element?
        var node = self
        while let parent = node.parent {
            if !node.kind.isTransparent { content = node }
            if parent.isLazy {
                guard parent.layoutParentKind == .list, !parent.isLazyGrid, parent.stickyRows == nil, let content,
                      content.storedStyle.height?.isFinite == true, content.storedStyle.layoutBox == nil else { return nil }
                return (parent, node, content)
            }
            node = parent
        }
        return nil
    }
}

extension LayoutEngine {
    func holdUnseenRows(_ root: Element) {
        guard seenRows != nil || !root.heldRows.isEmpty else { return }
        var held: [LayoutBoundary] = []
        swap(&held, &root.heldRows)
        var released: [LayoutBoundary] = []
        var seen = visibleResizeOnly || visibleReflowOnly ? nil : seenRows.map { SeenRows(self, $0) }
        held.removeAll { boundary in
            let e = boundary.element
            guard e.layoutHeld, e.topmostParent === root else { return true }
            if seen?.hides(e) == true { return false }
            release(e)
            released.append(boundary)
            return true
        }
        if seen != nil, root.boundaryCount > 0 {
            var boundaries: [LayoutBoundary] = []
            root.takeBoundaries(&boundaries)
            boundaries.removeAll { boundary in
                let e = boundary.element
                guard e.measuredFor == nil, e.topmostParent === root, seen?.hides(e) == true else { return false }
                e.layoutHeld = true
                held.append(boundary)
                return true
            }
            released += boundaries
            boundaries.removeAll(keepingCapacity: true)
            root.returnBoundaries(&boundaries)
        }
        if !released.isEmpty { root.adoptBoundaries(&released) }
        for boundary in held { boundary.element.fixedHeightRow?.row.holdsRowLayout = true }
        if !held.isEmpty || !root.heldRows.isEmpty { root.heldRows = held }
    }

    private func release(_ element: Element) {
        element.layoutHeld = false
        releasedRows = true
        var node: Element? = element
        while let e = node {
            e.holdsRowLayout = false
            e.touched = true
            e.cullPlain = 0
            node = e.parent
        }
    }

    public func takeReleasedRows() -> Bool {
        defer { releasedRows = false }
        return releasedRows
    }

    func releaseMeasuredRows(_ root: Element) -> Bool {
        guard root.heldRows.contains(where: { $0.element.measuredFor != nil }) else { return false }
        var released: [LayoutBoundary] = []
        root.heldRows.removeAll { boundary in
            let e = boundary.element
            guard e.measuredFor != nil else { return false }
            if e.layoutHeld, e.topmostParent === root {
                e.measuredFor = nil
                release(e)
                released.append(boundary)
            }
            return true
        }
        for boundary in root.heldRows { boundary.element.fixedHeightRow?.row.holdsRowLayout = true }
        guard !released.isEmpty else { return false }
        root.adoptBoundaries(&released)
        return true
    }

    func releaseSeenRows(_ root: Element) -> Bool {
        guard awaitsSeenRows(root) else { return false }
        holdUnseenRows(root)
        return root.boundaryCount > 0
    }

    public func awaitsSeenRows(_ root: Element) -> Bool {
        guard !root.heldRows.isEmpty else { return false }
        guard let seenRows else { return true }
        var seen = SeenRows(self, seenRows)
        return root.heldRows.contains { !seen.hides($0.element) }
    }

    public func holdsRows(_ root: Element) -> Bool { !root.heldRows.isEmpty }

    public func layOutHeldRow(of element: Element, _ layout: () -> Void) {
        let root = element.topmostParent
        guard !root.heldRows.isEmpty, let row = element.fixedHeightRow?.row,
              root.heldRows.contains(where: { $0.element.fixedHeightRow?.row === row }) else { return }
        shownRow = row
        layout()
        shownRow = nil
    }
}
