import AppKit
import Foundation
import Testing
@testable import SidebarIconCore

/// A square outline of the given thickness (in a 100-unit drawing), as one even-odd path.
private func ring(thickness t: Double) throws -> SVGShapes {
    let inner = 100 - t
    let svg = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
      <path fill-rule="evenodd" d="M0 0H100V100H0Z M\(t) \(t)V\(inner)H\(inner)V\(t)Z"/>
    </svg>
    """
    return try SVGShapeReader.read(Data(svg.utf8))
}

@Suite struct GlyphWeightTests {
    @Test func aLightOutlineIsNotHeavy() throws {
        let measure = try #require(GlyphWeight.measure(try ring(thickness: 6)))
        #expect(abs(measure.thinEnd - 6) < 1.5)
        #expect(!measure.isHeavy)
        #expect(GlyphWeight.warning(for: measure) == nil)
    }

    @Test func aHeavyOutlineIsFlaggedWithTheMeasuredFigure() throws {
        let measure = try #require(GlyphWeight.measure(try ring(thickness: 15)))
        #expect(measure.isHeavy)
        let message = try #require(GlyphWeight.warning(for: measure))
        #expect(message.contains("heavier than most system glyphs"))
        #expect(message.contains("\(String(format: "%.1f", measure.thinEnd))%"))
        #expect(message.contains("5–8%"))
    }

    /// A wide drawing is drawn smaller in the sidebar's square box, so its strokes are measured
    /// against the glyph's own height: a 12 % outline on a 1.25 : 1 drawing is still heavy.
    @Test func aWideDrawingIsMeasuredAgainstItsOwnHeight() throws {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 125 100">
          <path fill-rule="evenodd" d="M0 0H125V100H0Z M12 12V88H113V12Z"/>
        </svg>
        """
        let measure = try #require(GlyphWeight.measure(try SVGShapeReader.read(Data(svg.utf8))))
        #expect(abs(measure.thinEnd - 12) < 1.5)
        #expect(measure.isHeavy)
    }

    /// The motivating case: a heavy outline around thin interior marks.
    @Test func aHeavyOutlineAroundThinMarksIsHeavy() throws {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
          <path fill-rule="evenodd" d="M0 0H100V100H0Z M14 14V86H86V14Z"/>
          <path d="M45 30H55V70H45Z"/>
        </svg>
        """
        let measure = try #require(GlyphWeight.measure(try SVGShapeReader.read(Data(svg.utf8))))
        #expect(measure.isHeavy)
    }

    @Test func theThresholdSitsAboveTheSystemGlyphsAndBelowTheOwnersDrawings() {
        // 60 system symbols: the thin end is 5.2-8.0 % (90th percentile); the owner's three
        // drawings measure 12.2-13.4 % against the glyph's own height.
        #expect(GlyphWeight.heavyThreshold > 8.0)
        #expect(GlyphWeight.heavyThreshold < 12.2)
    }

    @Test func anEmptyImageHasNoMeasure() {
        #expect(GlyphWeight.measure(NSImage(size: NSSize(width: 10, height: 10))) == nil)
    }
}
