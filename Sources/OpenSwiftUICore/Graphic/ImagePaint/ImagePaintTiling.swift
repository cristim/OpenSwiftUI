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

    /// Returns nil when there is nothing to draw.
    package init?(imageSize: CGSize, sourceRect: CGRect, scale: CGFloat, origin: CGPoint, covering area: CGRect) {
        let source = sourceRect.standardized
        let scaled = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let tile = CGSize(width: source.width * scaled.width, height: source.height * scaled.height)
        // GUESS: a scale that is not positive draws nothing.
        guard scale > 0, tile.width > 0, tile.height > 0, !area.isEmpty else { return nil }
        let first = (x: ((area.minX - origin.x) / tile.width).rounded(.down), y: ((area.minY - origin.y) / tile.height).rounded(.down))
        let end = (x: ((area.maxX - origin.x) / tile.width).rounded(.up), y: ((area.maxY - origin.y) / tile.height).rounded(.up))
        // GUESS: more than about a million tiles (a source region far below a point in size) draws nothing instead of
        // stalling; this also keeps the indices within Int.
        let limit: CGFloat = 1_048_576
        guard (end.x - first.x) * (end.y - first.y) <= limit,
              abs(first.x) <= limit * limit, abs(first.y) <= limit * limit
        else { return nil }
        self.tile = tile
        self.image = CGRect(
            x: -source.minX * scaled.width, y: -source.minY * scaled.height,
            width: scaled.width, height: scaled.height
        )
        self.origin = origin
        self.columns = Int(first.x) ..< Int(end.x)
        self.rows = Int(first.y) ..< Int(end.y)
    }

    package func tileRect(column: Int, row: Int) -> CGRect {
        CGRect(
            x: origin.x + CGFloat(column) * tile.width, y: origin.y + CGFloat(row) * tile.height,
            width: tile.width, height: tile.height
        )
    }
}
