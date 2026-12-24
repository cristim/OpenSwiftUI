//
//  ImagePaint+Drawing.swift
//  OpenSwiftUICore

#if canImport(Darwin)
public import CoreGraphics
package import Foundation
import OpenSwiftUI_SPI

#if OPENSWIFTUI_DARLING
// Darling's CoreGraphics has these only as C functions; the names are the macOS SDK's.
private extension CGContext {
    func setShouldAntialias(_ shouldAntialias: Bool) { CGContextSetShouldAntialias(self, shouldAntialias) }
    func setAlpha(_ alpha: CGFloat) { CGContextSetAlpha(self, alpha) }
    func clip(to rect: CGRect) { CGContextClipToRect(self, rect) }
    func setFillColor(_ color: CGColor) { CGContextSetFillColorWithColor(self, color) }
    func setQuality(_ quality: CGInterpolationQuality) { CGContextSetInterpolationQuality(self, quality) }
    var userToDevice: CGAffineTransform { CGContextGetCTM(self) }
    var clipBounds: CGRect { CGContextGetClipBoundingBox(self) }
}
#else
private extension CGContext {
    func setQuality(_ quality: CGInterpolationQuality) { interpolationQuality = quality }
    var userToDevice: CGAffineTransform { ctm }
    var clipBounds: CGRect { boundingBoxOfClipPath }
}
#endif

private extension Image.Interpolation {
    var quality: CGInterpolationQuality? {
        switch self {
        case .none: CGInterpolationQuality(rawValue: 1)
        case .low: CGInterpolationQuality(rawValue: 2)
        case .medium: CGInterpolationQuality(rawValue: 4)
        case .high: CGInterpolationQuality(rawValue: 3)
        }
    }
}

extension ImageResolvedPaint: BitmapDrawablePaint {
    @discardableResult
    package func draw(in context: CGContext, path: CGPath, bounds: CGRect, style: FillStyle) -> Bool {
        guard !isClear else { return false }
        context.saveGState()
        defer { context.restoreGState() }
        context.setShouldAntialias(style.isAntialiased)
        if opacity != 1 {
            context.setAlpha(CGFloat(opacity))
        }
        context.addPath(path)
        if let color {
            context.setFillColor(color.cgColor)
            context.fillPath(using: style.isEOFilled ? .evenOdd : .winding)
            return true
        }
        context.clip(using: style.isEOFilled ? .evenOdd : .winding)

        let transform = context.userToDevice
        let pixelScale = CGSize(width: hypot(transform.a, transform.b), height: hypot(transform.c, transform.d))
        let visible = path.boundingBoxOfPath.intersection(context.clipBounds)
        guard let image, pixelScale.width > 0, pixelScale.height > 0, !visible.isEmpty,
              let tiling = ImagePaintTiling(
                imageSize: size, sourceRect: sourceRect, scale: scale,
                // One pixel more on each side: the snapped edge of the last tile may lie inside a partly covered pixel.
                origin: bounds.origin, covering: visible.insetBy(dx: -1 / pixelScale.width, dy: -1 / pixelScale.height),
                minimumTile: CGSize(width: 1 / pixelScale.width, height: 1 / pixelScale.height)
              )
        else { return false }
        // Antialiased tile edges would leave faint seams between neighbouring tiles.
        context.setShouldAntialias(false)
        if let quality = interpolation.quality {
            context.setQuality(quality)
        }

        // Tile edges go on whole pixels unless the transform turns them off the pixel grid.
        typealias Axis = ImagePaintTiling.DeviceAxis
        let x = transform.b == 0 ? Axis(scale: transform.a, offset: transform.tx)
            : transform.a == 0 ? Axis(scale: transform.b, offset: transform.ty) : nil
        let y = transform.c == 0 ? Axis(scale: transform.d, offset: transform.ty)
            : transform.d == 0 ? Axis(scale: transform.c, offset: transform.tx) : nil

        guard let block = tiling.block(pixelScale: pixelScale) else {
            for row in tiling.rows {
                for column in tiling.columns {
                    drawTile(image, of: tiling, at: tiling.tileRect(column: column, row: row, x: x, y: y), in: context)
                }
            }
            return true
        }
        guard let bitmap = makeBitmap(of: block, image: image, tiling: tiling) else { return false }
        for row in block.grid.rows {
            for column in block.grid.columns {
                let rect = block.grid.tileRect(column: column, row: row, x: x, y: y)
                context.saveGState()
                context.translateBy(x: rect.minX, y: rect.maxY)
                context.scaleBy(x: 1, y: -1)
                context.draw(bitmap, in: CGRect(origin: .zero, size: rect.size))
                context.restoreGState()
            }
        }
        return true
    }

    /// Draws one tile into `rect` of a context whose y axis points down.
    private func drawTile(_ image: CGImage, of tiling: ImagePaintTiling, at rect: CGRect, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: rect)
        // The tile's content follows its rect, which may have moved by part of a pixel.
        let stretch = CGSize(width: rect.width / tiling.tile.width, height: rect.height / tiling.tile.height)
        let frame = CGRect(
            x: rect.minX + tiling.image.minX * stretch.width, y: rect.minY + tiling.image.minY * stretch.height,
            width: tiling.image.width * stretch.width, height: tiling.image.height * stretch.height
        )
        context.translateBy(x: frame.minX, y: frame.minY)
        context.concatenate(CGAffineTransform(orientation: orientation, in: frame.size))
        // CGContext draws images with y up.
        let unrotated = frame.size.apply(orientation)
        context.translateBy(x: 0, y: unrotated.height)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: unrotated))
    }

    /// One tile, then copies of what is there at twice the distance until the block is full.
    private func makeBitmap(of block: ImagePaintTiling.Block, image: CGImage, tiling: ImagePaintTiling) -> CGImage? {
        let width = block.tileWidth * block.across
        let height = block.tileHeight * block.down
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = _CGBitmapContextCreate(width, height, space, CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.setShouldAntialias(false)

        context.saveGState()
        if let quality = interpolation.quality {
            context.setQuality(quality)
        }
        context.translateBy(x: 0, y: CGFloat(block.tileHeight))
        context.scaleBy(
            x: CGFloat(block.tileWidth) / tiling.tile.width, y: -CGFloat(block.tileHeight) / tiling.tile.height
        )
        drawTile(image, of: tiling, at: CGRect(origin: .zero, size: tiling.tile), in: context)
        context.restoreGState()

        if let exact = Image.Interpolation.none.quality {
            context.setQuality(exact)
        }
        /// Draws everything filled so far again, `offset` pixels further.
        func copy(to offset: CGPoint) -> Bool {
            guard let filled = context.makeImage() else { return false }
            context.draw(filled, in: CGRect(x: offset.x, y: offset.y, width: CGFloat(width), height: CGFloat(height)))
            return true
        }
        var filled = block.tileWidth
        while filled < width {
            guard copy(to: CGPoint(x: filled, y: 0)) else { return nil }
            filled *= 2
        }
        filled = block.tileHeight
        while filled < height {
            guard copy(to: CGPoint(x: 0, y: filled)) else { return nil }
            filled *= 2
        }
        return context.makeImage()
    }
}
#endif
