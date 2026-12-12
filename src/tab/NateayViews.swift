import AppKit

// Tab private build: the AppKit pieces of the black-and-white Settings window (variant B "pure white"). Colours,
// the LED font and the pixel icons come from `NateayTheme.swift`.

/// Segmented controls: a black capsule with a hairline border and mono uppercase labels; the selected segment is white
/// with black text. Only the painting changes; AppKit still lays out, hit-tests and keyboard-navigates the segments.
final class NateaySegmentedControl: NSSegmentedControl {
    override class var cellClass: AnyClass? {
        get { NateaySegmentedCell.self }
        set {}
    }
}

final class NateaySegmentedCell: NSSegmentedCell {
    static let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .medium)

    static func labelAttributes(selected: Bool, enabled: Bool) -> [NSAttributedString.Key: Any] {
        let color = selected ? NateayTheme.accentInk : NateayTheme.dim
        return [.font: font, .kern: 1.2, .foregroundColor: enabled ? color : color.withAlphaComponent(0.4)]
    }

    /// Width a segment needs so its uppercase mono label is never truncated.
    static func segmentWidth(for label: String) -> CGFloat {
        (NSAttributedString(string: label.uppercased(), attributes: labelAttributes(selected: false, enabled: true)).size().width + 26).rounded(.up)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView) {
        let outline = NSBezierPath(roundedRect: cellFrame.insetBy(dx: 0.5, dy: 0.5), xRadius: 7, yRadius: 7)
        NateayTheme.void.setFill()
        outline.fill()
        NateayTheme.edge.setStroke()
        outline.lineWidth = 1
        outline.stroke()
        // Not `drawInterior`: it paints AppKit's own (blue) selected-segment bezel before calling `drawSegment`, which
        // showed as a blue rim around our white segment. Segment frames follow the explicit widths, scaled to the cell.
        var widths = (0..<segmentCount).map { width(forSegment: $0) }
        if widths.contains(0) { widths = Array(repeating: 1, count: segmentCount) }
        let total = widths.reduce(0, +)
        guard total > 0 else { return }
        var x = cellFrame.minX
        for segment in 0..<segmentCount {
            let frame = NSRect(x: x, y: cellFrame.minY, width: widths[segment] * cellFrame.width / total, height: cellFrame.height)
            drawSegment(segment, inFrame: frame, with: controlView)
            x = frame.maxX
        }
    }

    override func drawSegment(_ segment: Int, inFrame frame: NSRect, with controlView: NSView) {
        let selected = isSelected(forSegment: segment)
        if selected {
            NateayTheme.accent.setFill()
            NSBezierPath(roundedRect: frame.insetBy(dx: 1.5, dy: 2.5), xRadius: 5, yRadius: 5).fill()
        } else if segment > 0 && !isSelected(forSegment: segment - 1) {
            NateayTheme.hairline.setFill()
            NSRect(x: frame.minX - 0.5, y: frame.minY + 5, width: 1, height: max(0, frame.height - 10)).fill()
        }
        let text = NSAttributedString(string: (label(forSegment: segment) ?? "").uppercased(),
                                      attributes: Self.labelAttributes(selected: selected, enabled: isEnabled && isEnabled(forSegment: segment)))
        let size = text.size()
        text.draw(at: NSPoint(x: (frame.midX - size.width / 2).rounded(), y: (frame.midY - size.height / 2).rounded()))
    }
}

/// Toggles: on = white track with a black knob, off = dark track with a grey knob.
enum NateayToggle {
    static func draw(in rect: NSRect, isOn: Bool, isEnabled: Bool) {
        let height = min(rect.height, 18)
        let width = min(rect.width, (height * 1.75).rounded())
        let track = NSRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height)
        let alpha: CGFloat = isEnabled ? 1 : 0.4
        (isOn ? NateayTheme.accent : NateayTheme.edge).withAlphaComponent(alpha).setFill()
        NSBezierPath(roundedRect: track, xRadius: height / 2, yRadius: height / 2).fill()
        let knob = height - 4
        let knobX = isOn ? track.maxX - knob - 2 : track.minX + 2
        (isOn ? NateayTheme.accentInk : NateayTheme.dim).withAlphaComponent(alpha).setFill()
        NSBezierPath(ovalIn: NSRect(x: knobX, y: track.midY - knob / 2, width: knob, height: knob)).fill()
    }
}

/// Text in the LED pixel font of the `$NATEAY` board.
final class PixelLabel: NSImageView {
    init(_ text: String, dot: CGFloat, gap: CGFloat = 1, color: NSColor, unlit: NSColor? = nil) {
        super.init(frame: .zero)
        image = PixelFont.image(text, dot: dot, gap: gap, color: color, unlit: unlit)
        imageScaling = .scaleNone
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentHuggingPriority(.required, for: .vertical)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        setAccessibilityElement(false)
    }

    required init?(coder: NSCoder) {
        fatalError("Class only supports programmatic initialization")
    }
}

/// Sidebar selection: a dark pill with a short white bar at its leading edge, instead of the accent-coloured pill.
final class NateaySidebarRowView: NSTableRowView {
    override var isEmphasized: Bool {
        get { false }
        set {}
    }

    override var interiorBackgroundStyle: NSView.BackgroundStyle { isSelected ? .emphasized : .normal }

    override func drawSelection(in dirtyRect: NSRect) {
        let pill = bounds.insetBy(dx: 10, dy: 2)
        NateayTheme.pill.setFill()
        NSBezierPath(roundedRect: pill, xRadius: 8, yRadius: 8).fill()
        NateayTheme.accent.setFill()
        NSBezierPath(roundedRect: NSRect(x: pill.minX - 7, y: pill.minY + 8, width: 3, height: max(0, pill.height - 16)), xRadius: 1.5, yRadius: 1.5).fill()
    }
}

/// The three Appearance style cards, drawn in the `$NATEAY` look with the maker's own apps.
final class NateayStylePreview: NSView {
    enum Kind: String {
        case thumbnails, appIcons = "app_icons", titles
    }

    private static let green = NateayTheme.rgb(0x7fbf8e)
    private static let red = NateayTheme.rgb(0xe0675e)
    /// Every preview alive, so the Glass transparency slider can redraw them while it moves.
    private static let live = NSHashTable<NateayStylePreview>.weakObjects()
    let kind: Kind

    /// Redraws every preview's glass for the current Glass transparency (called while the slider moves).
    static func refreshAll() {
        live.allObjects.forEach { $0.needsDisplay = true }
    }

    static func make(forImageNamed name: String) -> NateayStylePreview? {
        Kind(rawValue: name).map { NateayStylePreview($0) }
    }

    init(_ kind: Kind) {
        self.kind = kind
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.masksToBounds = true
        Self.live.add(self)
    }

    required init?(coder: NSCoder) {
        fatalError("Class only supports programmatic initialization")
    }

    override var isFlipped: Bool { true }

    /// The card size comes from this: the original pictures were about this big.
    override var intrinsicContentSize: NSSize { NSSize(width: 210, height: 131) }

    override func draw(_ dirtyRect: NSRect) {
        NSGradient(starting: NateayTheme.rgb(0x101418), ending: NateayTheme.void)?.draw(in: bounds, relativeCenterPosition: NSPoint(x: -0.4, y: -0.5))
        desktop()
        let panel = bounds.insetBy(dx: (bounds.width * 0.1).rounded(), dy: (bounds.height * 0.12).rounded())
        glass(panel, radius: 8)
        switch kind {
        case .thumbnails: drawThumbnails(panel)
        case .appIcons: drawAppIcons(panel)
        case .titles: drawTitles(panel)
        }
    }

    /// A hint of a desktop behind the glass (soft diagonal light bands), so the card shows how see-through it is.
    private func desktop() {
        NateayTheme.ink.withAlphaComponent(0.09).setFill()
        for offset in stride(from: -bounds.height, to: bounds.width, by: 46) {
            let band = NSBezierPath()
            band.move(to: NSPoint(x: offset, y: bounds.maxY))
            band.line(to: NSPoint(x: offset + 14, y: bounds.maxY))
            band.line(to: NSPoint(x: offset + 14 + bounds.height, y: bounds.minY))
            band.line(to: NSPoint(x: offset + bounds.height, y: bounds.minY))
            band.close()
            band.fill()
        }
    }

    /// The glass hides as much of the desktop as Settings → Appearance → Glass transparency says.
    private func glass(_ rect: NSRect, radius: CGFloat) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        NateayTheme.rgb(0x0a0a0c, NateayTheme.glassPreviewOpacity(transparencyPercent: Preferences.glassTransparency)).setFill()
        path.fill()
        NateayTheme.ink.withAlphaComponent(0.18).setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    private func drawThumbnails(_ panel: NSRect) {
        let inset = panel.insetBy(dx: 6, dy: 6)
        let stripHeight = (inset.height * 0.24).rounded()
        let tileWidth = ((inset.width - 6) / 2).rounded(.down)
        let tileHeight = inset.height - stripHeight - 4
        for (index, icon) in [PixelIcon.claude, .chart].enumerated() {
            let tile = NSRect(x: inset.minX + CGFloat(index) * (tileWidth + 6), y: inset.minY, width: tileWidth, height: tileHeight)
            if index == 1 {
                NateayTheme.accent.withAlphaComponent(0.12).setFill()
                NSBezierPath(roundedRect: tile, xRadius: 5, yRadius: 5).fill()
                NateayTheme.accent.setStroke()
                let outline = NSBezierPath(roundedRect: tile.insetBy(dx: 0.75, dy: 0.75), xRadius: 5, yRadius: 5)
                outline.lineWidth = 1.5
                outline.stroke()
            }
            icon.image(dot: 1, color: NateayTheme.ink).draw(at: NSPoint(x: tile.minX + 4, y: tile.minY + 4), from: .zero, operation: .sourceOver, fraction: 1)
            let window = NSRect(x: tile.minX + 4, y: tile.minY + 15, width: tile.width - 8, height: max(0, tile.height - 19))
            NateayTheme.rgb(0x111216).setFill()
            NSBezierPath(roundedRect: window, xRadius: 3, yRadius: 3).fill()
            index == 0 ? terminalLines(window) : chartBars(window)
        }
        let stripTop = inset.maxY - stripHeight
        NateayTheme.ink.withAlphaComponent(0.12).setFill()
        NSRect(x: inset.minX + 8, y: stripTop, width: inset.width - 16, height: 1).fill()
        let icons: [PixelIcon] = [.robinhood, .terminal, .music]
        let iconSize = PixelGrid.size(PixelIcon.robinhood.rows, dot: 1, gap: 1)
        let totalWidth = CGFloat(icons.count) * iconSize.width + CGFloat(icons.count - 1) * 10
        for (index, icon) in icons.enumerated() {
            let x = inset.midX - totalWidth / 2 + CGFloat(index) * (iconSize.width + 10)
            icon.image(dot: 1, color: NateayTheme.dim).draw(at: NSPoint(x: x, y: stripTop + (stripHeight - iconSize.height) / 2 + 1), from: .zero, operation: .sourceOver, fraction: 1)
        }
    }

    private func terminalLines(_ window: NSRect) {
        NateayTheme.ink.withAlphaComponent(0.3).setFill()
        for (index, fraction) in [0.7, 0.45, 0.8, 0.35, 0.6].enumerated() {
            let y = window.minY + 5 + CGFloat(index) * 4
            guard y + 2 < window.maxY else { break }
            NSRect(x: window.minX + 4, y: y, width: (window.width - 8) * CGFloat(fraction), height: 2).fill()
        }
    }

    private func chartBars(_ window: NSRect) {
        let heights: [CGFloat] = [0.3, 0.45, 0.35, 0.55, 0.5, 0.7, 0.6, 0.85]
        let barWidth = max(2, (window.width - 10) / CGFloat(heights.count * 2))
        for (index, fraction) in heights.enumerated() {
            let height = (window.height - 8) * fraction
            (index % 3 == 2 ? Self.red : Self.green).setFill()
            NSRect(x: window.minX + 5 + CGFloat(index) * barWidth * 2, y: window.maxY - 4 - height, width: barWidth, height: height).fill()
        }
    }

    private func drawAppIcons(_ panel: NSRect) {
        let icons: [PixelIcon] = [.chart, .robinhood, .terminal, .claude]
        let side = min((panel.width - 14 - 9 * 3) / 4, panel.height - 16).rounded(.down)
        let totalWidth = side * 4 + 9 * 3
        for (index, icon) in icons.enumerated() {
            let tile = NSRect(x: panel.midX - totalWidth / 2 + CGFloat(index) * (side + 9), y: panel.midY - side / 2, width: side, height: side)
            let path = NSBezierPath(roundedRect: tile, xRadius: side * 0.24, yRadius: side * 0.24)
            NateayTheme.void.setFill()
            path.fill()
            let selected = icon == .robinhood
            (selected ? NateayTheme.accent : NateayTheme.edge).setStroke()
            path.lineWidth = selected ? 1.5 : 1
            path.stroke()
            let dot = max(1, ((side * 0.6) / 13).rounded(.down))
            let image = icon.image(dot: dot, color: NateayTheme.ink)
            image.draw(at: NSPoint(x: tile.midX - image.size.width / 2, y: tile.midY - image.size.height / 2), from: .zero, operation: .sourceOver, fraction: 1)
        }
    }

    private func drawTitles(_ panel: NSRect) {
        let rows = ["$ claude", "> tradingview", "> robinhood", "> tradovate"]
        let inset = panel.insetBy(dx: 6, dy: 6)
        let rowHeight = (inset.height / CGFloat(rows.count)).rounded(.down)
        let font = NSFont.monospacedSystemFont(ofSize: min(10, max(7, rowHeight * 0.55)), weight: .regular)
        for (index, text) in rows.enumerated() {
            let row = NSRect(x: inset.minX, y: inset.minY + CGFloat(index) * rowHeight, width: inset.width, height: rowHeight)
            let selected = text == "> robinhood"
            if selected {
                NateayTheme.accent.setFill()
                NSBezierPath(roundedRect: row.insetBy(dx: 0, dy: 1), xRadius: 4, yRadius: 4).fill()
            }
            let label = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: selected ? NateayTheme.accentInk : NateayTheme.dim])
            label.draw(at: NSPoint(x: row.minX + 6, y: row.midY - label.size().height / 2))
        }
    }
}
