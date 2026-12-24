//
//  BitmapDrawablePaint.swift
//  OpenSwiftUICore
//
//  Darling: paints that draw through Core Graphics (the pinned OpenSwiftUI draws none through GraphicsContext).

#if canImport(Darwin)
public import CoreGraphics
import OpenSwiftUI_SPI

package protocol BitmapDrawablePaint: ResolvedPaint {
    /// Draws the paint clipped to `path` into a context whose y axis points down. `bounds` is the rect of the shape.
    @discardableResult
    func draw(in context: CGContext, path: CGPath, bounds: CGRect, style: FillStyle) -> Bool
}

extension BitmapDrawablePaint {
    /// The paint clipped to `path`, as a bitmap of `size` points at `scale`. `path` and `bounds` are in the coordinates of
    /// the layer: origin at its top left, y down.
    package func makeImage(path: CGPath, bounds: CGRect, size: CGSize, scale: CGFloat) -> CGImage? {
        let width = Int((size.width * scale).rounded(.up))
        let height = Int((size.height * scale).rounded(.up))
        guard width > 0, height > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = _CGBitmapContextCreate(width, height, space, CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // y down, in points, as the shape's own coordinates are.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        guard draw(in: context, path: path, bounds: bounds, style: FillStyle()) else { return nil }
        return context.makeImage()
    }
}
#endif
