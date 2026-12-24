//
//  ImagePaintTiling.swift
//  OpenSwiftUICore
//
//  Darling: where the tiles of an ImagePaint go.

package import Foundation

/// A grid of equal tiles, anchored at `origin`, each showing `sourceRect` of the image. All coordinates have y down.
package struct ImagePaintTiling: Equatable {
    /// The size of one tile.
    package var tile: CGSize
    /// Where the whole image goes, relative to the origin of a tile. A tile shows only the part of it inside the tile.
    package var image: CGRect
    package var origin: CGPoint
    package var columns: Range<Int>
    package var rows: Range<Int>

    /// Returns nil when there is nothing to draw. A tile is at least `minimumTile`, the size of a device pixel.
    package init?(
        imageSize: CGSize, sourceRect: CGRect, scale: CGFloat, origin: CGPoint, covering area: CGRect,
        minimumTile: CGSize = .zero
    ) {
        let source = sourceRect.standardized
        var scaled = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        var tile = CGSize(width: source.width * scaled.width, height: source.height * scaled.height)
        // GUESS: a scale that is not positive and finite draws nothing.
        guard scale > 0, scale.isFinite, tile.width > 0, tile.height > 0, !area.isEmpty else { return nil }
        // GUESS: a tile smaller than a device pixel is drawn one pixel large.
        if tile.width < minimumTile.width {
            scaled.width *= minimumTile.width / tile.width
            tile.width = minimumTile.width
        }
        if tile.height < minimumTile.height {
            scaled.height *= minimumTile.height / tile.height
            tile.height = minimumTile.height
        }
        let first = (x: ((area.minX - origin.x) / tile.width).rounded(.down), y: ((area.minY - origin.y) / tile.height).rounded(.down))
        let end = (x: ((area.maxX - origin.x) / tile.width).rounded(.up), y: ((area.maxY - origin.y) / tile.height).rounded(.up))
        // Keeps the indices within Int.
        let limit: CGFloat = 1e12
        guard [first.x, first.y, end.x, end.y].allSatisfy({ abs($0) <= limit }) else { return nil }
        self.tile = tile
        self.image = CGRect(
            x: -source.minX * scaled.width, y: -source.minY * scaled.height,
            width: scaled.width, height: scaled.height
        )
        self.origin = origin
        self.columns = Int(first.x) ..< Int(end.x)
        self.rows = Int(first.y) ..< Int(end.y)
    }

    /// How one axis of the shape maps to device pixels: `scale * value + offset`.
    package struct DeviceAxis: Equatable {
        package var scale: CGFloat
        package var offset: CGFloat

        package init(scale: CGFloat, offset: CGFloat) {
            self.scale = scale
            self.offset = offset
        }

        /// `value` moved to the nearest edge between two pixels.
        func snap(_ value: CGFloat) -> CGFloat {
            ((scale * value + offset).rounded() - offset) / scale
        }
    }

    /// The rect of a tile. With the device axes its edges are on whole pixels, the same for both tiles that share one, so
    /// that no pixel is painted twice or missed.
    package func tileRect(column: Int, row: Int, x: DeviceAxis? = nil, y: DeviceAxis? = nil) -> CGRect {
        // From the index, not the neighbour's edge plus a size, which could round differently.
        func edge(_ index: Int, _ origin: CGFloat, _ length: CGFloat, _ axis: DeviceAxis?) -> CGFloat {
            let value = origin + CGFloat(index) * length
            return axis?.snap(value) ?? value
        }
        let left = edge(column, origin.x, tile.width, x)
        let top = edge(row, origin.y, tile.height, y)
        return CGRect(
            x: left, y: top,
            width: edge(column + 1, origin.x, tile.width, x) - left, height: edge(row + 1, origin.y, tile.height, y) - top
        )
    }

    /// A bitmap of whole tiles, drawn repeatedly in place of many single tiles.
    package struct Block: Equatable {
        /// The pixels of one tile in the bitmap.
        package var tileWidth: Int
        package var tileHeight: Int
        /// The tiles in the bitmap.
        package var across: Int
        package var down: Int
        /// Where the copies of the bitmap go: its `tile` is the size of the whole block.
        package var grid: ImagePaintTiling
    }

    /// Returns nil when the tiles are to be drawn one by one: they are few, or a side of one is over 1024 device pixels,
    /// which the bitmap could only hold blurred (and then there are fewer tiles than a thousandth of the pixels). The
    /// bitmap has at most 1024 pixels a side and, unless it holds every tile of an axis, covers at least 256 of them.
    package func block(pixelScale: CGSize) -> Block? {
        guard Double(columns.count) * Double(rows.count) > 4096 else { return nil }
        let side = 1024
        guard tile.width * pixelScale.width <= CGFloat(side), tile.height * pixelScale.height <= CGFloat(side) else {
            return nil
        }
        func pixels(_ length: CGFloat) -> Int {
            Int(max(1, length.rounded()))
        }
        let tileWidth = pixels(tile.width * pixelScale.width)
        let tileHeight = pixels(tile.height * pixelScale.height)
        let across = max(1, min(columns.count, side / tileWidth))
        let down = max(1, min(rows.count, side / tileHeight))
        func blocks(_ tiles: Range<Int>, _ count: Int) -> Range<Int> {
            let first = (Double(tiles.lowerBound) / Double(count)).rounded(.down)
            let end = (Double(tiles.upperBound) / Double(count)).rounded(.up)
            return Int(first) ..< Int(end)
        }
        var grid = self
        grid.tile = CGSize(width: tile.width * CGFloat(across), height: tile.height * CGFloat(down))
        grid.columns = blocks(columns, across)
        grid.rows = blocks(rows, down)
        return Block(tileWidth: tileWidth, tileHeight: tileHeight, across: across, down: down, grid: grid)
    }
}
