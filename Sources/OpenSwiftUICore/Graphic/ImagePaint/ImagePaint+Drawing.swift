//
//  ImagePaint+Drawing.swift
//  OpenSwiftUICore

#if canImport(Darwin)
public import CoreGraphics

#if OPENSWIFTUI_DARLING
// Darling's CoreGraphics has these only as C functions; the names are the macOS SDK's.
private extension CGContext {
    func setShouldAntialias(_ shouldAntialias: Bool) { CGContextSetShouldAntialias(self, shouldAntialias) }
    func setAlpha(_ alpha: CGFloat) { CGContextSetAlpha(self, alpha) }
    func clip(to rect: CGRect) { CGContextClipToRect(self, rect) }
}
#endif

extension ImageResolvedPaint: BitmapDrawablePaint {
    @discardableResult
    package func draw(in context: CGContext, path: CGPath, bounds: CGRect, style: FillStyle) -> Bool {
        guard let image, !isClear,
              let tiling = ImagePaintTiling(
                imageSize: size, sourceRect: sourceRect, scale: scale,
                origin: bounds.origin, covering: path.boundingBoxOfPath
              )
        else { return false }

        context.saveGState()
        defer { context.restoreGState() }
        context.setShouldAntialias(style.isAntialiased)
        context.addPath(path)
        context.clip(using: style.isEOFilled ? .evenOdd : .winding)
        // Antialiased tile edges would leave faint seams between neighbouring tiles.
        context.setShouldAntialias(false)
        if opacity != 1 {
            context.setAlpha(CGFloat(opacity))
        }
        for row in tiling.rows {
            for column in tiling.columns {
                let tile = tiling.tileRect(column: column, row: row)
                context.saveGState()
                context.clip(to: tile)
                let frame = tiling.image.offsetBy(dx: tile.minX, dy: tile.minY)
                context.translateBy(x: frame.minX, y: frame.minY)
                context.concatenate(CGAffineTransform(orientation: orientation, in: frame.size))
                // CGContext draws images with y up.
                let unrotated = frame.size.apply(orientation)
                context.translateBy(x: 0, y: unrotated.height)
                context.scaleBy(x: 1, y: -1)
                context.draw(image, in: CGRect(origin: .zero, size: unrotated))
                context.restoreGState()
            }
        }
        return true
    }
}
#endif
