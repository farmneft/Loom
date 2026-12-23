import Foundation

struct LoomSearchPlaceholderRaster: Equatable {
    let size: CGSize
    let pixelWidth: Int
    let pixelHeight: Int
    let textPosition: CGPoint

    init(lineWidth: CGFloat, lineHeight: CGFloat, baseline: CGFloat, scale: CGFloat) {
        let text = CGSize(width: ceil(lineWidth), height: ceil(lineHeight))
        size = CGSize(width: text.width + 4, height: text.height)
        pixelWidth = Int((size.width * scale).rounded())
        pixelHeight = Int((size.height * scale).rounded())
        textPosition = CGPoint(x: ((size.width - text.width) / 2).rounded(), y: baseline)
    }

    var isDrawable: Bool { pixelWidth > 0 && pixelHeight > 0 }
}

struct LoomSearchImageNames: Equatable {
    private var revision = 0
    private(set) var search = ""
    private(set) var clear = ""
    private(set) var placeholder = ""

    mutating func advance(hasPlaceholder: Bool) {
        revision += 1
        search = "loom.search.icon.\(revision)"
        clear = "loom.search.clear.\(revision)"
        placeholder = hasPlaceholder ? "loom.search.placeholder.\(revision)" : ""
    }

    static func owns(_ name: String) -> Bool { name.hasPrefix("loom.search.") }
}
