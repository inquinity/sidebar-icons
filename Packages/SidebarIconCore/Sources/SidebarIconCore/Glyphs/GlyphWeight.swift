import AppKit
import Foundation

/// How heavy a glyph drawing is compared with the system's own glyphs, measured on the drawing the
/// way the sidebar shows it (the template's Regular-M glyph in its box).
///
/// A drawing with a heavy outline and small interior marks clogs at sidebar size: the marks shrink
/// to a pixel or two and the gaps between them fill in. The measure is the width of the strokes
/// as a share of the glyph's height, taken at 256 px so the figures don't depend on the 16 pt
/// rasterisation. Calibrated on 60 system symbols (2026-11-27): the thin end of their strokes is
/// 5.2–8.0 % of the height (median 6.8 %, 90th percentile 8.0 %); the owner's three drawings measure
/// 12.2–13.4 % against the glyph's own height and look heavy and clogged next to them.
public enum GlyphWeight {
    public struct Measure: Sendable, Equatable {
        /// The width of the thin end of the strokes (the 10th percentile, weighted by length), as a
        /// percentage of the glyph's height.
        public var thinEnd: Double
        /// The typical stroke width (the median), the same way.
        public var typical: Double

        public var isHeavy: Bool { thinEnd > GlyphWeight.heavyThreshold }
    }

    /// Above this, the thin end of a drawing's strokes is heavier than that of every system glyph
    /// measured (maximum 8.0 %, apart from solid symbols), with margin on both sides.
    public static let heavyThreshold = 9.0

    /// The range of the thin end across the system glyphs measured, for the message.
    public static let systemRange = "5–8%"

    public static func warning(for measure: Measure) -> String? {
        guard measure.isHeavy else { return nil }
        return "Strokes are heavier than most system glyphs (\(format(measure.thinEnd)) of the height at the thin end; system glyphs \(systemRange)). Thinner lines keep small details clear at sidebar size."
    }

    /// The measure for a drawing, or nil when it can't be rendered.
    public static func measure(_ shapes: SVGShapes) -> Measure? {
        guard let svg = SymbolTemplatePreview.svg(fromTemplate: SymbolTemplateWriter.template(for: shapes)),
              let image = NSImage(data: Data(svg.utf8)) else { return nil }
        return measure(image)
    }

    /// The measure for any image, drawn to fit a 256 px square with a margin.
    public static func measure(_ image: NSImage, pixels n: Int = 256) -> Measure? {
        guard image.size.width > 0, image.size.height > 0,
              let context = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data
        else { return nil }
        // The pixel buffer belongs to `context`: keep it alive while the pixels are read.
        return withExtendedLifetime(context) { measure(image, pixels: n, context: context, data: data) }
    }

    private static func measure(_ image: NSImage, pixels n: Int, context: CGContext, data: UnsafeMutableRawPointer) -> Measure? {
        let box = CGFloat(n) * 0.875
        let scale = min(box / image.size.width, box / image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        image.draw(in: NSRect(x: (CGFloat(n) - width) / 2, y: (CGFloat(n) - height) / 2, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()

        let alpha = data.assumingMemoryBound(to: UInt8.self)
        var runs: [Int] = []
        // The glyph's own height (its ink), not the box's: a wide drawing is drawn smaller in the
        // box, and the strokes are compared with the glyph as the sidebar shows it.
        var firstRow = n
        var lastRow = -1
        for horizontal in [true, false] {
            for line in 0..<n {
                var run = 0
                for step in 0..<n {
                    let index = horizontal ? line * n + step : step * n + line
                    if alpha[index * 4 + 3] >= 128 {
                        run += 1
                        if horizontal { firstRow = min(firstRow, line); lastRow = max(lastRow, line) }
                    } else if run > 0 {
                        runs.append(run)
                        run = 0
                    }
                }
                if run > 0 { runs.append(run) }
            }
        }
        let glyphHeight = Double(lastRow - firstRow + 1)
        guard !runs.isEmpty, lastRow >= firstRow, glyphHeight >= 1 else { return nil }
        runs.sort()
        let total = runs.reduce(0, +)
        func percentile(_ share: Double) -> Double {
            var sum = 0
            for run in runs {
                sum += run
                if Double(sum) >= share * Double(total) { return 100 * Double(run) / glyphHeight }
            }
            return 0
        }
        return Measure(thinEnd: percentile(0.1), typical: percentile(0.5))
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.1f%%", value)
    }
}
