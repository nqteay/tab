import AppKit

/// Tab private build: the black-and-white `$NATEAY` look (the LED board on github.com/nqteay), shared by the
/// Settings window, the icons and the switcher. Pure AppKit drawing, no app state, so it also compiles into
/// `unit-tests`.
enum NateayTheme {
    static let void = rgb(0x000000)
    static let panel = rgb(0x0b0b0b)
    static let pill = rgb(0x141414)
    static let hairline = rgb(0x1a1a1a)
    static let edge = rgb(0x2a2a2a)
    static let ink = rgb(0xf4f4f4)
    static let dim = rgb(0x9a9a9a)
    static let faint = rgb(0x4a4a4a)
    /// Variant B "pure white": selected things are white, with black text on them.
    static let accent = ink
    static let accentInk = rgb(0x000000)

    /// The macOS Tab-key symbol (⇥): the app, menubar and Settings-sidebar icon.
    static func tabSymbol(pointSize: CGFloat, weight: NSFont.Weight = .semibold, color: NSColor) -> NSImage {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        return NSImage(systemSymbolName: "arrow.right.to.line", accessibilityDescription: "Tab")?.withSymbolConfiguration(configuration) ?? NSImage()
    }

    /// Settings → Appearance → Glass transparency starts here: the approved 0.35 black tint over the clear glass.
    static let defaultGlassTransparency = 65

    /// How strongly the switcher's Liquid Glass is tinted for a "Glass transparency" setting in percent:
    /// 100 leaves the glass clear, 0 tints it solid. Values outside 0–100 are clamped.
    static func glassTintAlpha(transparencyPercent: Int) -> CGFloat {
        CGFloat(100 - min(max(transparencyPercent, 0), 100)) / 100
    }

    /// The tint itself: black in the dark theme, white in the light theme so its dark text stays readable.
    /// None at all when fully transparent, which leaves the glass exactly as macOS draws it.
    static func glassTint(transparencyPercent: Int, dark: Bool) -> NSColor? {
        let alpha = glassTintAlpha(transparencyPercent: transparencyPercent)
        guard alpha > 0 else { return nil }
        return rgb(dark ? 0x000000 : 0xffffff, alpha)
    }

    /// How much of the glass itself shows: all of it up to the default, then fading to nothing at 100. Apple's glass
    /// stays frosted however little it's tinted, so fading it is what makes the top of the slider really see-through.
    static func glassOpacity(transparencyPercent: Int) -> CGFloat {
        let percent = CGFloat(min(max(transparencyPercent, 0), 100))
        let knee = CGFloat(defaultGlassTransparency)
        guard percent > knee else { return 1 }
        return (100 - percent) / (100 - knee)
    }

    /// How much of the desktop the glass hides, for the Settings preview cards: the frost hides about half of what's
    /// behind the glass, and the tint hides its share of the rest.
    static func glassPreviewOpacity(transparencyPercent: Int) -> CGFloat {
        let frost = 0.5 * glassOpacity(transparencyPercent: transparencyPercent)
        let tint = glassTintAlpha(transparencyPercent: transparencyPercent)
        return 1 - (1 - frost) * (1 - tint)
    }

    static func rgb(_ value: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((value >> 16) & 0xff) / 255, green: CGFloat((value >> 8) & 0xff) / 255,
                blue: CGFloat(value & 0xff) / 255, alpha: alpha)
    }
}

/// Where Liquid Glass meets its window's edge, macOS draws a thin bright line along the top and bottom, above any
/// tint, so the darker the glass the more it shows. The switcher hides it: the glass is `trim` points bigger than the
/// box on every side, and the box clips it, cutting that edge off. The geometry, in the box's coordinates.
enum GlassEdgeTrim {
    static func glassFrame(boxSize: NSSize, trim: CGFloat) -> NSRect {
        NSRect(origin: .zero, size: boxSize).insetBy(dx: -max(trim, 0), dy: -max(trim, 0))
    }

    /// Keeps the glass's rounded corners parallel to the box's, `trim` outside them.
    static func glassCornerRadius(boxCornerRadius: CGFloat, trim: CGFloat) -> CGFloat {
        boxCornerRadius + max(trim, 0)
    }
}

/// A grid of LED dots ("1" = lit), drawn top row first.
enum PixelGrid {
    static func size(_ rows: [String], dot: CGFloat, gap: CGFloat) -> NSSize {
        let columns = CGFloat(rows.map { $0.count }.max() ?? 0)
        return NSSize(width: max(0, columns * (dot + gap) - gap), height: max(0, CGFloat(rows.count) * (dot + gap) - gap))
    }

    static func image(_ rows: [String], dot: CGFloat, gap: CGFloat, color: NSColor, unlit: NSColor? = nil) -> NSImage {
        NSImage(size: size(rows, dot: dot, gap: gap), flipped: true) { _ in
            for (y, row) in rows.enumerated() {
                for (x, bit) in row.enumerated() {
                    guard let fill = bit == "1" ? color : unlit else { continue }
                    let cell = NSRect(x: CGFloat(x) * (dot + gap), y: CGFloat(y) * (dot + gap), width: dot, height: dot)
                    fill.setFill()
                    NSBezierPath(roundedRect: cell, xRadius: dot * 0.2, yRadius: dot * 0.2).fill()
                }
            }
            return true
        }
    }
}

/// The 5x7 LED font of the `$NATEAY` board on github.com/nqteay, copied verbatim from that repo's `tools/build.py`.
enum PixelFont {
    static let glyphs: [Character: String] = [
        " ": "000/000/000/000/000/000/000",
        "!": "00100/00100/00100/00100/00100/00000/00100",
        "#": "01010/01010/11111/01010/11111/01010/01010",
        "$": "00100/01111/10100/01110/00101/11110/00100",
        "%": "11001/11010/00010/00100/01000/01011/10011",
        "+": "00000/00100/00100/11111/00100/00100/00000",
        "-": "00000/00000/00000/11111/00000/00000/00000",
        ".": "00000/00000/00000/00000/00000/01100/01100",
        "/": "00001/00010/00010/00100/01000/01000/10000",
        "0": "01110/10001/10011/10101/11001/10001/01110",
        "1": "00100/01100/00100/00100/00100/00100/01110",
        "2": "01110/10001/00001/00010/00100/01000/11111",
        "3": "11110/00001/00001/01110/00001/00001/11110",
        "4": "00010/00110/01010/10010/11111/00010/00010",
        "5": "11111/10000/11110/00001/00001/10001/01110",
        "6": "00110/01000/10000/11110/10001/10001/01110",
        "7": "11111/00001/00010/00100/01000/01000/01000",
        "8": "01110/10001/10001/01110/10001/10001/01110",
        "9": "01110/10001/10001/01111/00001/00010/01100",
        ":": "00000/00100/00100/00000/00100/00100/00000",
        ">": "01000/00100/00010/00001/00010/00100/01000",
        "@": "01110/10001/10111/10101/10111/10000/01111",
        "A": "01110/10001/10001/11111/10001/10001/10001",
        "B": "11110/10001/10001/11110/10001/10001/11110",
        "C": "01110/10001/10000/10000/10000/10001/01110",
        "D": "11110/10001/10001/10001/10001/10001/11110",
        "E": "11111/10000/10000/11110/10000/10000/11111",
        "F": "11111/10000/10000/11110/10000/10000/10000",
        "G": "01110/10001/10000/10111/10001/10001/01111",
        "H": "10001/10001/10001/11111/10001/10001/10001",
        "I": "01110/00100/00100/00100/00100/00100/01110",
        "J": "00111/00010/00010/00010/00010/10010/01100",
        "K": "10001/10010/10100/11000/10100/10010/10001",
        "L": "10000/10000/10000/10000/10000/10000/11111",
        "M": "10001/11011/10101/10101/10001/10001/10001",
        "N": "10001/11001/10101/10011/10001/10001/10001",
        "O": "01110/10001/10001/10001/10001/10001/01110",
        "P": "11110/10001/10001/11110/10000/10000/10000",
        "Q": "01110/10001/10001/10001/10101/10010/01101",
        "R": "11110/10001/10001/11110/10100/10010/10001",
        "S": "01111/10000/10000/01110/00001/00001/11110",
        "T": "11111/00100/00100/00100/00100/00100/00100",
        "U": "10001/10001/10001/10001/10001/10001/01110",
        "V": "10001/10001/10001/10001/10001/01010/00100",
        "W": "10001/10001/10001/10101/10101/10101/01010",
        "X": "10001/10001/01010/00100/01010/10001/10001",
        "Y": "10001/10001/01010/00100/00100/00100/00100",
        "Z": "11111/00001/00010/00100/01000/10000/11111",
        "_": "00000/00000/00000/00000/00000/00000/11111",
        "~": "00000/00000/01000/10101/00010/00000/00000",
        "·": "00000/00000/00000/00100/00000/00000/00000",
        "▲": "000000000/000010000/000111000/001111100/011111110/111111111/000000000",
        "▼": "000000000/111111111/011111110/001111100/000111000/000010000/000000000",
    ]

    /// Seven rows of "0"/"1"; glyphs are joined by one blank column, unknown characters render as a space.
    static func rows(_ text: String) -> [String] {
        let characters = Array(text.uppercased())
        var rows = Array(repeating: "", count: 7)
        for (index, character) in characters.enumerated() {
            let glyph = (glyphs[character] ?? glyphs[" "]!).split(separator: "/").map(String.init)
            for row in 0..<7 {
                rows[row] += glyph[row] + (index < characters.count - 1 ? "0" : "")
            }
        }
        return rows
    }

    static func image(_ text: String, dot: CGFloat, gap: CGFloat, color: NSColor, unlit: NSColor? = nil) -> NSImage {
        PixelGrid.image(rows(text), dot: dot, gap: gap, color: color, unlit: unlit)
    }
}

/// 7x7 pixel icons for the Settings sidebar, the style previews and the app/menubar `$`.
enum PixelIcon: String, CaseIterable {
    case appearance, controls, general, exceptions, dollar, claude, chart, robinhood, terminal, music

    var rows: [String] {
        switch self {
        case .appearance: return ["0111110", "1000001", "1011101", "1010101", "1011101", "1000001", "0111110"]
        case .controls: return ["1100011", "1100011", "0111110", "0100010", "0111110", "1100011", "1100011"]
        case .general: return ["0010100", "0111110", "1100011", "0100010", "1100011", "0111110", "0010100"]
        case .exceptions: return ["1000001", "0100010", "0010100", "0001000", "0010100", "0100010", "1000001"]
        case .dollar: return PixelFont.rows("$").map { "0" + $0 + "0" }
        case .claude: return ["0010100", "1001001", "0101010", "0011100", "0101010", "1001001", "0010100"]
        case .chart: return ["0000001", "0000010", "0100100", "1011000", "0000000", "1111111", "0000000"]
        case .robinhood: return ["0000011", "0000110", "0001110", "0011100", "0111000", "0110000", "1000000"]
        case .terminal: return ["1000000", "0100000", "0010000", "0100000", "1000111", "0000000", "0000000"]
        case .music: return ["0001111", "0001001", "0001001", "0001001", "0111001", "1111011", "0110011"]
        }
    }

    func image(dot: CGFloat, color: NSColor, gap: CGFloat = 1) -> NSImage {
        PixelGrid.image(rows, dot: dot, gap: gap, color: color)
    }
}
