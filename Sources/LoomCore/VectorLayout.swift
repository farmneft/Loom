import LoomGeometry

public struct VectorLayerPlan: Equatable {
    public static let budget = 24

    public var layerable: Bool
    public let cost: Int
    public let gradientPaint: Bool

    public init(_ c: VectorContent) {
        var layerable = true
        for k in c.clips where !k.userSpace { layerable = false }
        for g in c.gradients {
            if g.spread != 0 { layerable = false }
            if g.radial, g.coords[0] != g.coords[3] || g.coords[1] != g.coords[4] || g.coords[5] != 0 { layerable = false }
        }
        var cost = 0
        var gradientPaint = false
        for n in c.nodes {
            if n.group {
                cost += (n.opacity < 1 || n.clip >= 0 ? 1 : 0) + (n.clip >= 0 ? 1 : 0)
                continue
            }
            for p in [n.fill, n.stroke] {
                switch p {
                case .none: break
                case .gradient: cost += 3; gradientPaint = true
                default: cost += 1
                }
            }
            if n.clip >= 0 { cost += 2 }
        }
        self.layerable = layerable
        self.cost = cost
        self.gradientPaint = gradientPaint
    }

    public func usesLayers(animated: Bool, rasterize: Bool?) -> Bool {
        guard layerable else { return false }
        if let rasterize { return !rasterize }
        return animated || (cost <= VectorLayerPlan.budget && !gradientPaint)
    }
}

extension VectorContent {
    public func placement(in size: CGSize) -> CGAffineTransform {
        let vb = CGRect(x: CGFloat(viewBox[0]), y: CGFloat(viewBox[1]), width: CGFloat(viewBox[2]), height: CGFloat(viewBox[3]))
        var sx = size.width / vb.width, sy = size.height / vb.height
        var tx: CGFloat = 0, ty: CGFloat = 0
        if align != 0 {
            let k = slice ? max(sx, sy) : min(sx, sy)
            sx = k
            sy = k
            tx = (size.width - vb.width * k) * CGFloat((Int(align) - 1) % 3) / 2
            ty = (size.height - vb.height * k) * CGFloat((Int(align) - 1) / 3) / 2
        }
        return CGAffineTransform(a: sx, b: 0, c: 0, d: sy, tx: tx - vb.minX * sx, ty: ty - vb.minY * sy)
    }
}
