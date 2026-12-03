import CoreGraphics
import Foundation

/// Label slots read from a label-sheet template PDF.
///
/// The template's first page is scanned for stroked/filled vector shapes. Page
/// borders and tiny marks are ignored, and the most common shape size is taken
/// as the label size. Coordinates are PDF points with the origin bottom-left.
struct LabelTemplate {
    var name: String
    var pageBox: CGRect
    var labels: [CGRect]          // top-to-bottom, then left-to-right
    var cornerRadius: CGFloat

    var labelSize: CGSize { labels.first?.size ?? .zero }

    enum LoadError: LocalizedError {
        case unreadable, noLabels
        var errorDescription: String? {
            switch self {
            case .unreadable: return "The template PDF could not be opened."
            case .noLabels: return "No label shapes were found in the template PDF."
            }
        }
    }

    static func load(url: URL) throws -> LabelTemplate {
        guard let doc = CGPDFDocument(url as CFURL), let page = doc.page(at: 1) else {
            throw LoadError.unreadable
        }
        let box = page.getBoxRect(.mediaBox)
        let shapes = PathCollector.shapes(on: page)

        let pageArea = box.width * box.height
        let candidates = shapes.filter {
            $0.rect.width * $0.rect.height <= 0.5 * pageArea
                && $0.rect.width >= 36 && $0.rect.height >= 36
        }
        guard !candidates.isEmpty else { throw LoadError.noLabels }

        // Keep the most common size (within 1 pt): those are the label slots.
        func sameSize(_ a: CGRect, _ b: CGRect) -> Bool {
            abs(a.width - b.width) <= 1 && abs(a.height - b.height) <= 1
        }
        let reference = candidates.max { a, b in
            candidates.filter { sameSize($0.rect, a.rect) }.count
                < candidates.filter { sameSize($0.rect, b.rect) }.count
        }!
        let slots = candidates.filter { sameSize($0.rect, reference.rect) }

        let labels = slots.map(\.rect).sorted {
            let a = $0.maxY.rounded(), b = $1.maxY.rounded()
            return a != b ? a > b : $0.minX < $1.minX
        }
        let radius = min(slots.first?.radius ?? 0,
                         labels[0].width / 2, labels[0].height / 2)

        return LabelTemplate(name: url.deletingPathExtension().lastPathComponent,
                             pageBox: box, labels: labels, cornerRadius: radius)
    }

    /// Templates shipped inside the app (Resources/<name>.pdf). The first is the default.
    /// OL5030: 8 rectangles, 3.375 × 2.3125 in. OL5375: 20 circles, 2 in.
    static let bundledNames = ["OL5030", "OL5375"]

    /// A template shipped inside the app, matched case-insensitively (default: OL5030).
    static func bundled(_ name: String = bundledNames[0]) throws -> LabelTemplate {
        guard let canonical = bundledNames.first(where: { $0.caseInsensitiveCompare(name) == .orderedSame }),
              let url = Bundle.main.url(forResource: canonical, withExtension: "pdf")
                ?? Bundle.module.url(forResource: canonical, withExtension: "pdf")
        else { throw LoadError.unreadable }
        return try load(url: url)
    }

    /// A built-in template name (e.g. "OL5375") or a path to a template PDF.
    static func resolve(_ nameOrPath: String) throws -> LabelTemplate {
        bundledNames.contains(where: { $0.caseInsensitiveCompare(nameOrPath) == .orderedSame })
            ? try bundled(nameOrPath)
            : try load(url: URL(fileURLWithPath: nameOrPath))
    }

    var isBundled: Bool { Self.bundledNames.contains(name) }

    /// Width ÷ height of one label (1 for round labels).
    var labelAspect: CGFloat { labelSize.height > 0 ? labelSize.width / labelSize.height : 1 }

    /// True when the label slots are circles (corner radius is half the side).
    var isRound: Bool {
        abs(labelSize.width - labelSize.height) <= 1 && cornerRadius >= labelSize.width / 2 - 1
    }
}

// MARK: - Content-stream scanner

/// Walks a page's content stream and records the bounding box of every painted path.
private final class PathCollector {
    struct Shape { var rect: CGRect; var radius: CGFloat }

    var ctm = CGAffineTransform.identity
    var ctmStack: [CGAffineTransform] = []
    var points: [CGPoint] = []
    var current = CGPoint.zero      // untransformed current point
    var firstCurveRadius: CGFloat?
    var shapes: [Shape] = []

    func add(_ p: CGPoint) { points.append(p.applying(ctm)) }

    func finishPath(paint: Bool) {
        defer { points = []; firstCurveRadius = nil }
        guard paint, let first = points.first else { return }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for p in points {
            minX = min(minX, p.x); maxX = max(maxX, p.x)
            minY = min(minY, p.y); maxY = max(maxY, p.y)
        }
        shapes.append(Shape(rect: CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY),
                            radius: firstCurveRadius ?? 0))
    }

    static func shapes(on page: CGPDFPage) -> [Shape] {
        let collector = PathCollector()
        guard let table = CGPDFOperatorTableCreate() else { return [] }

        func me(_ info: UnsafeMutableRawPointer?) -> PathCollector {
            Unmanaged<PathCollector>.fromOpaque(info!).takeUnretainedValue()
        }

        CGPDFOperatorTableSetCallback(table, "q") { _, info in
            let c = me(info); c.ctmStack.append(c.ctm)
        }
        CGPDFOperatorTableSetCallback(table, "Q") { _, info in
            let c = me(info); if let t = c.ctmStack.popLast() { c.ctm = t }
        }
        CGPDFOperatorTableSetCallback(table, "cm") { s, info in
            let n = popNumbers(s, 6)
            let m = CGAffineTransform(a: n[0], b: n[1], c: n[2], d: n[3], tx: n[4], ty: n[5])
            let c = me(info); c.ctm = m.concatenating(c.ctm)
        }
        CGPDFOperatorTableSetCallback(table, "m") { s, info in
            let n = popNumbers(s, 2); let c = me(info)
            c.current = CGPoint(x: n[0], y: n[1]); c.add(c.current)
        }
        CGPDFOperatorTableSetCallback(table, "l") { s, info in
            let n = popNumbers(s, 2); let c = me(info)
            c.current = CGPoint(x: n[0], y: n[1]); c.add(c.current)
        }
        // Curves: record control points (enough for a bounding box of label shapes)
        // and, for the first one, the corner radius it spans.
        let curve: CGPDFOperatorCallback = { s, info in
            let n = popNumbers(s, 6); let c = me(info)
            let end = CGPoint(x: n[4], y: n[5])
            if c.firstCurveRadius == nil {
                let a = c.current.applying(c.ctm), b = end.applying(c.ctm)
                c.firstCurveRadius = min(abs(b.x - a.x), abs(b.y - a.y))
            }
            c.add(CGPoint(x: n[0], y: n[1])); c.add(CGPoint(x: n[2], y: n[3])); c.add(end)
            c.current = end
        }
        CGPDFOperatorTableSetCallback(table, "c", curve)
        let curve4: CGPDFOperatorCallback = { s, info in   // v / y: 4 operands
            let n = popNumbers(s, 4); let c = me(info)
            let end = CGPoint(x: n[2], y: n[3])
            if c.firstCurveRadius == nil {
                let a = c.current.applying(c.ctm), b = end.applying(c.ctm)
                c.firstCurveRadius = min(abs(b.x - a.x), abs(b.y - a.y))
            }
            c.add(CGPoint(x: n[0], y: n[1])); c.add(end)
            c.current = end
        }
        CGPDFOperatorTableSetCallback(table, "v", curve4)
        CGPDFOperatorTableSetCallback(table, "y", curve4)
        CGPDFOperatorTableSetCallback(table, "re") { s, info in
            let n = popNumbers(s, 4); let c = me(info)
            c.add(CGPoint(x: n[0], y: n[1]))
            c.add(CGPoint(x: n[0] + n[2], y: n[1] + n[3]))
            c.current = CGPoint(x: n[0], y: n[1])
        }
        let paint: CGPDFOperatorCallback = { _, info in me(info).finishPath(paint: true) }
        for op in ["S", "s", "f", "F", "f*", "B", "B*", "b", "b*"] {
            CGPDFOperatorTableSetCallback(table, op, paint)
        }
        CGPDFOperatorTableSetCallback(table, "n") { _, info in me(info).finishPath(paint: false) }

        let stream = CGPDFContentStreamCreateWithPage(page)
        let info = Unmanaged.passUnretained(collector).toOpaque()
        let scanner = CGPDFScannerCreate(stream, table, info)
        CGPDFScannerScan(scanner)
        CGPDFScannerRelease(scanner)
        CGPDFContentStreamRelease(stream)
        CGPDFOperatorTableRelease(table)
        return collector.shapes
    }
}

/// Pops `count` numbers from the scanner and returns them in operand order.
private func popNumbers(_ scanner: CGPDFScannerRef, _ count: Int) -> [CGFloat] {
    var out = [CGFloat](repeating: 0, count: count)
    for i in stride(from: count - 1, through: 0, by: -1) {
        var v: CGPDFReal = 0
        CGPDFScannerPopNumber(scanner, &v)
        out[i] = v
    }
    return out
}
