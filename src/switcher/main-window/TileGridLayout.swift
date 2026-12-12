import Foundation
import CoreGraphics

/// Thumbnail sizes and tile positions depend only on window dimensions and the viewport. The same
/// inputs can be laid out off-main while a summon is pending or reused on a later presentation.
///
/// Coordinates are the document view's: y grows downward (`FlippedView`), origin at the top-left in LTR and
/// at the top-right in RTL.
enum TileGridLayout {
    struct Source: Equatable {
        let size: CGSize?
        let isIcon: Bool
        /// Local restyle: an app with no open window. A trailing run of these becomes the bottom strip.
        var isWindowless = false
    }

    /// Local restyle: apps without windows get square tiles, and a trailing run of them sits in shorter rows
    /// under the windows. `tileSide` is both the tile width and the strip row height. `edgeInset` is the space
    /// between the grid's bottom and the box's edge under the strip (`TilesView` uses it as the box's bottom padding
    /// there): the strip gets as much room above it as below it, so its icons sit halfway between the divider and
    /// the bottom edge of the box.
    struct Strip: Equatable {
        let iconSize: CGFloat
        let tileSide: CGFloat
        var edgeInset: CGFloat = 0
    }

    struct Metrics: Equatable {
        let thumbnailLimit: CGSize
        let minTileWidth: CGFloat
        let fixedContentWidth: CGFloat?
        let horizontalInsets: CGFloat
        let tileHeight: CGFloat
        let widthMax: CGFloat
        let padding: CGFloat
        let isLeftToRight: Bool
        var searchVisible = false
        var strip: Strip? = nil
    }

    struct Plan {
        let sources: [Source]
        let metrics: Metrics
        let thumbnailSizes: [CGSize]
        let widths: [CGFloat]
        let layout: Result
        let viewportWidth: CGFloat
        let stripStart: Int?

        init(_ sources: [Source], _ metrics: Metrics) {
            self.sources = sources
            self.metrics = metrics
            let strip = metrics.strip
            let sizes = sources.map { source -> CGSize in
                if let strip, source.isWindowless { return CGSize(width: strip.iconSize, height: strip.iconSize) }
                return TileGridLayout.thumbnailSize(source, limit: metrics.thumbnailLimit)
            }
            thumbnailSizes = sizes
            let tileWidths = zip(sources, sizes).map { source, size -> CGFloat in
                if let strip, source.isWindowless { return strip.tileSide }
                return max(((metrics.fixedContentWidth ?? size.width) + metrics.horizontalInsets).rounded(), metrics.minTileWidth).rounded()
            }
            widths = tileWidths
            stripStart = strip == nil ? nil : TileGridLayout.stripStart(sources)
            var grid = compute(Input(widths: tileWidths, tileHeight: metrics.tileHeight, widthMax: metrics.widthMax,
                padding: metrics.padding, isLeftToRight: metrics.isLeftToRight,
                stripStart: stripStart, stripTileHeight: strip?.tileSide ?? 0,
                stripLead: strip.map { metrics.padding / 2 + $0.edgeInset } ?? 0))
            let minimum = (metrics.searchVisible || widths.isEmpty) ? min(metrics.widthMax, 320) : 0
            viewportWidth = max(min(grid.maxX, metrics.widthMax), minimum)
            let crop = metrics.isLeftToRight ? 0 : rightToLeftCropOffset(layoutWidth: metrics.widthMax, viewportWidth: viewportWidth)
            for row in grid.rows {
                let offset = centeringOffset(row.lazy.map { tileWidths[$0] }, padding: metrics.padding, within: viewportWidth)
                let shift = metrics.isLeftToRight ? offset : -crop - offset
                for index in row { grid.origins[index].x += shift }
            }
            layout = grid
        }

        func matches(_ sources: [Source], _ metrics: Metrics) -> Bool {
            self.metrics == metrics && self.sources == sources
        }

        /// Local restyle: drawn as a bare centered icon. Includes a windowless app that isn't at the end.
        func isStripTile(_ position: Int) -> Bool {
            metrics.strip != nil && sources[position].isWindowless
        }
    }

    /// Local restyle: index of the first source in the trailing run of windowless apps; nil when the last
    /// source isn't one.
    static func stripStart(_ sources: [Source]) -> Int? {
        guard let last = sources.indices.last, sources[last].isWindowless else { return nil }
        var start = last
        while start > 0 && sources[start - 1].isWindowless { start -= 1 }
        return start
    }

    /// Local restyle: the divider above the strip, half a gap under the windows and as far above the strip as the
    /// strip is above the box's edge; nil when no windows are above it.
    static func stripDividerY(_ plan: Plan) -> CGFloat? {
        guard let start = plan.stripStart, start > 0 else { return nil }
        return plan.layout.origins[start].y - plan.metrics.padding - (plan.metrics.strip?.edgeInset ?? 0)
    }

    static func thumbnailSize(_ source: Source, limit: CGSize) -> CGSize {
        guard let size = source.size, size.width > 0, size.height > 0 else { return .zero }
        let imageWidth = size.width
        let imageHeight = size.height
        let thumbnailWidthMax = limit.width
        let thumbnailHeightMax = limit.height
        // don't stretch very small windows; keep them 1:1 in the switcher
        if !source.isIcon && imageWidth < thumbnailWidthMax && imageHeight < thumbnailHeightMax {
            return size
        }
        let thumbnailHeight = min(imageHeight, thumbnailHeightMax)
        let thumbnailWidth = min(imageWidth, thumbnailWidthMax)
        let imageRatio = imageWidth / imageHeight
        let thumbnailRatio = thumbnailWidth / thumbnailHeight
        var width: CGFloat
        var height: CGFloat
        if thumbnailRatio > imageRatio {
            // Keep the height and reduce the width
            width = imageWidth * thumbnailHeight / imageHeight
            height = thumbnailHeight
        } else if thumbnailRatio < imageRatio {
            // Keep the width and reduce the height
            width = thumbnailWidth
            height = imageHeight * thumbnailWidth / imageWidth
        } else {
            // Enlarge the height to the maximum height and enlarge the width
            width = thumbnailHeightMax / imageHeight * imageWidth
            height = thumbnailHeightMax
        }
        return NSSize(width: width.rounded(), height: height.rounded())
    }

    struct Input {
        var widths: [CGFloat]
        var tileHeight: CGFloat
        var widthMax: CGFloat
        var padding: CGFloat
        var isLeftToRight: Bool
        /// Local restyle: the tile at this index opens the strip on a new row; it and every later row use
        /// `stripTileHeight`, and that first strip row gets `stripLead` more room above it.
        var stripStart: Int?
        var stripTileHeight: CGFloat
        var stripLead: CGFloat

        init(widths: [CGFloat], tileHeight: CGFloat, widthMax: CGFloat, padding: CGFloat, isLeftToRight: Bool = true,
             stripStart: Int? = nil, stripTileHeight: CGFloat = 0, stripLead: CGFloat = 0) {
            self.widths = widths
            self.tileHeight = tileHeight
            self.widthMax = widthMax
            self.padding = padding
            self.isLeftToRight = isLeftToRight
            self.stripStart = stripStart
            self.stripLead = stripLead
            self.stripTileHeight = stripTileHeight
        }
    }

    struct Result: Equatable {
        /// One per input width, in the same order.
        var origins: [CGPoint]
        /// One per input width: the height of the row the tile sits in.
        var heights: [CGFloat]
        /// Input indexes, grouped by row. Always holds at least one row, empty input included.
        var rows: [[Int]]
        /// What the panel is sized from: the far edge of the widest run of tiles, and the bottom of the
        /// last row. Both include the padding that follows the tile.
        var maxX: CGFloat
        var maxY: CGFloat

        func forEachPosition(leftToRight: Bool, _ apply: (Int, Int, RowPosition) -> Void) {
            for (rowIndex, row) in rows.enumerated() {
                for (column, index) in row.enumerated() {
                    apply(index, rowIndex, RowPosition(column: column, count: row.count, leftToRight: leftToRight))
                }
            }
        }
    }

    struct RowPosition {
        let columnFromLeft: Int
        let count: Int

        init(column: Int, count: Int, leftToRight: Bool) {
            self.count = count
            columnFromLeft = leftToRight ? column : count - 1 - column
        }

        /// The label may extend into a neighbouring icon's space, up to twice its own tile width.
        /// At a physical edge it grows inward, including when the reading direction is RTL.
        func labelBounds(tileWidth: CGFloat, titleWidth: CGFloat, viewportWidth: CGFloat,
                         inset: CGFloat, edgePadding: CGFloat) -> (x: CGFloat, width: CGFloat) {
            let atLeft = columnFromLeft == 0
            let atRight = columnFromLeft == count - 1
            let edges = (atLeft ? 1 : 0) + (atRight ? 1 : 0)
            let padding = CGFloat(edges) * edgePadding
            let maximum = min(tileWidth * CGFloat(min(count, 2)), viewportWidth) - inset * 2
            var width = max(min(titleWidth, maximum), tileWidth) - padding
            if edges == 1 && titleWidth <= width - padding { width -= padding }
            if atLeft { return (edgePadding, width) }
            if atRight { return (tileWidth - width - edgePadding, width) }
            return (-max(0, (width - tileWidth) / 2), width)
        }
    }

    static func compute(_ input: Input) -> Result {
        var advance = input.padding
        var y = input.padding
        var maxX = CGFloat(0)
        var origins = [CGPoint]()
        var heights = [CGFloat]()
        var rows = [[Int]()]
        var rowHeight = input.tileHeight
        for (index, width) in input.widths.enumerated() {
            let startsStrip = index == input.stripStart
            if !rows[rows.count - 1].isEmpty && (startsStrip || (advance + width + input.padding).rounded(.down) > input.widthMax) {
                rows.append([])
                advance = input.padding
                y = (y + rowHeight + input.padding + (startsStrip ? input.stripLead : 0)).rounded(.down)
            }
            if startsStrip { rowHeight = input.stripTileHeight }
            origins.append(CGPoint(x: advance, y: y))
            heights.append(rowHeight)
            rows[rows.count - 1].append(index)
            advance = (advance + width + input.padding).rounded(.down)
            maxX = max(maxX, advance)
        }
        if !input.isLeftToRight {
            let rightEdge = max(input.widthMax, maxX)
            for i in origins.indices { origins[i].x = rightEdge - origins[i].x - input.widths[i] }
        }
        return Result(origins: origins, heights: heights, rows: rows, maxX: maxX, maxY: y + rowHeight + input.padding)
    }

    static func centeringOffset<Widths: Collection>(_ widths: Widths, padding: CGFloat, within: CGFloat) -> CGFloat where Widths.Element == CGFloat {
        guard !widths.isEmpty else { return 0 }
        let rowWidth = widths.reduce(padding) { $0 + $1 + padding }
        return max(0, ((within - rowWidth) / 2).rounded())
    }

    /// RTL origins start at the maximum layout width, before the panel shrinks to its content.
    static func rightToLeftCropOffset(layoutWidth: CGFloat, viewportWidth: CGFloat) -> CGFloat {
        max(0, layoutWidth - viewportWidth)
    }

    /// The auto size: the first candidate whose grid fits in `heightMax`, and the last candidate when none
    /// do. `measure` is called once for every candidate up to and including the chosen one, in order — the
    /// production caller applies the size to `Appearance` inside it before laying the grid out, so the
    /// appearance is left on the size this returns.
    static func firstSizeThatFits<Size>(_ candidates: [Size], heightMax: CGFloat, measure: (Size) -> CGFloat) -> Size? {
        for (position, candidate) in candidates.enumerated() {
            if measure(candidate) <= heightMax || position == candidates.count - 1 { return candidate }
        }
        return nil
    }

}
