import XCTest

/// Pins Tab's pixel font and icons: rows are the glyphs of the $NATEAY LED board (github.com/nqteay,
/// `tools/build.py`), joined with one blank column, and every text the Settings window draws has its glyphs.
final class NateayThemeTests: XCTestCase {
    func testRowsJoinGlyphsWithOneBlankColumn() {
        let rows = PixelFont.rows("AB")
        XCTAssertEqual(rows.count, 7)
        XCTAssertTrue(rows.allSatisfy { $0.count == 11 })
        XCTAssertEqual(rows[0], "01110" + "0" + "11110")
    }

    func testUnknownCharactersRenderAsSpace() {
        XCTAssertEqual(PixelFont.rows("A€")[3], PixelFont.rows("A ")[3])
    }

    func testLowercaseIsUppercased() {
        XCTAssertEqual(PixelFont.rows("nateay"), PixelFont.rows("NATEAY"))
    }

    func testEveryTextWeDrawHasAllItsGlyphs() {
        let texts = ["TAB", "@NATEAY · @NQTEAY", "APPEARANCE", "CONTROLS", "GENERAL", "EXCEPTIONS",
                     "PRIVATE BUILD · NO UPDATES · NO TELEMETRY", "OPEN SOURCE · NO UPDATES · NO TELEMETRY"]
        for text in texts {
            for character in text {
                XCTAssertNotNil(PixelFont.glyphs[character], "missing glyph \(character) in \(text)")
            }
        }
    }

    func testIconsAreSevenBySeven() {
        for icon in PixelIcon.allCases {
            XCTAssertEqual(icon.rows.count, 7, "\(icon)")
            XCTAssertTrue(icon.rows.allSatisfy { $0.count == 7 }, "\(icon)")
        }
    }

    /// The app, menubar and sidebar icon is the macOS Tab-key symbol (⇥); it must exist on this macOS.
    func testTabSymbolRendersAtTheRequestedSize() {
        let image = NateayTheme.tabSymbol(pointSize: 17, color: .white)
        XCTAssertGreaterThan(image.size.width, 10)
        XCTAssertGreaterThan(image.size.height, 10)
    }

    func testImageSizeFollowsDotsAndGaps() {
        XCTAssertEqual(PixelFont.image("A", dot: 3, gap: 1, color: .white).size, NSSize(width: 19, height: 27))
    }

    /// Settings → Appearance → Glass transparency: the more transparent, the lighter the tint over the glass.
    func testGlassTintAlphaIsTheOppositeOfTransparency() {
        XCTAssertEqual(NateayTheme.glassTintAlpha(transparencyPercent: 0), 1, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassTintAlpha(transparencyPercent: 30), 0.7, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassTintAlpha(transparencyPercent: 100), 0, accuracy: 0.0001)
    }

    /// Out of the slider's range (a hand-edited preference), the glass stays between solid and fully clear.
    func testGlassTransparencyOutsideTheSliderRangeIsClamped() {
        XCTAssertEqual(NateayTheme.glassTintAlpha(transparencyPercent: -20), 1, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassTintAlpha(transparencyPercent: 140), 0, accuracy: 0.0001)
    }

    /// The default must keep the approved look: a 0.35 black tint over the clear glass.
    func testDefaultTransparencyKeepsTheApprovedTint() {
        XCTAssertEqual(NateayTheme.defaultGlassTransparency, 65)
        XCTAssertEqual(NateayTheme.glassTintAlpha(transparencyPercent: NateayTheme.defaultGlassTransparency), 0.35, accuracy: 0.0001)
    }

    /// Black over the glass in the dark theme; white in the light theme, so its dark text stays readable.
    func testGlassTintIsBlackInTheDarkThemeAndWhiteInTheLightTheme() {
        let dark = NateayTheme.glassTint(transparencyPercent: 60, dark: true)?.usingColorSpace(.sRGB)
        XCTAssertEqual(dark?.redComponent ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(dark?.alphaComponent ?? -1, 0.4, accuracy: 0.001)
        let light = NateayTheme.glassTint(transparencyPercent: 60, dark: false)?.usingColorSpace(.sRGB)
        XCTAssertEqual(light?.redComponent ?? -1, 1, accuracy: 0.001)
        XCTAssertEqual(light?.alphaComponent ?? -1, 0.4, accuracy: 0.001)
    }

    /// At 100 % there is no tint at all (nil), not an invisible one, so the glass is left exactly as macOS draws it.
    func testFullyTransparentGlassHasNoTint() {
        XCTAssertNil(NateayTheme.glassTint(transparencyPercent: 100, dark: true))
        XCTAssertNil(NateayTheme.glassTint(transparencyPercent: 100, dark: false))
    }

    /// Above the default the glass itself fades, so 100 % is truly see-through; at or below the default it's whole.
    func testGlassFadesOnlyAboveTheDefault() {
        XCTAssertEqual(NateayTheme.glassOpacity(transparencyPercent: 0), 1, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassOpacity(transparencyPercent: 65), 1, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassOpacity(transparencyPercent: 86), 0.4, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassOpacity(transparencyPercent: 100), 0, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassOpacity(transparencyPercent: 130), 0, accuracy: 0.0001)
    }

    /// The Settings preview shows how much of the desktop the glass hides: all of it at 0 %, none at 100 %, and
    /// less and less in between, so dragging the slider visibly changes the card.
    func testPreviewHidesLessOfTheDesktopAsTransparencyGoesUp() {
        XCTAssertEqual(NateayTheme.glassPreviewOpacity(transparencyPercent: 0), 1, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassPreviewOpacity(transparencyPercent: 65), 0.675, accuracy: 0.0001)
        XCTAssertEqual(NateayTheme.glassPreviewOpacity(transparencyPercent: 100), 0, accuracy: 0.0001)
        let samples = stride(from: 0, through: 100, by: 5).map { NateayTheme.glassPreviewOpacity(transparencyPercent: $0) }
        XCTAssertEqual(samples, samples.sorted(by: >))
    }

    /// The glass sticks out `trim` points past the switcher box on every side, so the box's clip cuts its bright edge off.
    func testTrimmedGlassSticksOutOfTheBoxOnEverySide() {
        XCTAssertEqual(GlassEdgeTrim.glassFrame(boxSize: NSSize(width: 400, height: 200), trim: 3),
                       NSRect(x: -3, y: -3, width: 406, height: 206))
    }

    /// The glass's corners stay parallel to the box's rounded corners, so no bright corner peeks in.
    func testGlassCornerFollowsTheBoxCorner() {
        XCTAssertEqual(GlassEdgeTrim.glassCornerRadius(boxCornerRadius: 26, trim: 3), 29)
    }

    /// A negative trim (a hand-edited dial) means no trim, never a glass smaller than the box.
    func testNegativeTrimMeansNoTrim() {
        XCTAssertEqual(GlassEdgeTrim.glassFrame(boxSize: NSSize(width: 400, height: 200), trim: -2),
                       NSRect(x: 0, y: 0, width: 400, height: 200))
        XCTAssertEqual(GlassEdgeTrim.glassCornerRadius(boxCornerRadius: 26, trim: -2), 26)
    }
}
