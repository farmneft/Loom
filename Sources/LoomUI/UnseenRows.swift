import Foundation
import LoomCore

extension LoomView {
    func holdUnseenRows() {
        layoutEngine.seenRows = runtime.hasGeometryBindings ? nil : { [weak self] scroll in self?.rowReach(of: scroll) }
    }

    private func rowReach(of scroll: Element) -> LoomRowReach? {
        guard committed, !drawsHeldRows, activeTextSearches == 0, !isLiveResizing, accessibilityRowProxyPolicy == nil, !plugins.contains(where: \.blocksScrollFastPath),
              let layer = scroll.renderObject as? ScrollLayer, !layer.hasResiduals else { return nil }
        let offset = scroll.scrollOffset.y
        var top = min(offset, visualScrollOffset(of: scroll).y), bottom = max(offset, visualScrollOffset(of: scroll).y)
        for reach in [layer.glideAhead(at: offset), layer.activeTrail, layer.revealFrom.map { $0.y...$0.y }].compactMap({ $0 }) {
            top = min(top, reach.lowerBound)
            bottom = max(bottom, reach.upperBound)
        }
        bottom += scroll.frame.height
        let margins = renderMargins
        return LoomRowReach(redrawn: (top - margins.create)...(bottom + margins.create), created: (top - margins.keep)...(bottom + margins.keep))
    }

    @discardableResult
    func layOutSeenRows() -> Bool {
        guard layoutEngine.awaitsSeenRows(runtime.root) else { return false }
        layoutEngine.layout(runtime.root, in: bounds.size)
        return true
    }

    func drawHeldRows() {
        guard layoutEngine.holdsRows(runtime.root), !hasPendingUpdate else { return }
        drawsHeldRows = true
        layOutHeldChanges()
        drawsHeldRows = false
    }
}
