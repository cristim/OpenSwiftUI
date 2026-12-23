// Copyright (C) 2026 Lubos Dolezel

#if canImport(CoreGraphics)
public import CoreGraphics
import OpenSwiftUI_SPI

@available(OpenSwiftUI_v3_0, *)
extension GraphicsContext {
    /// An image resolved against the context's environment, ready to be drawn.
    public struct ResolvedImage {
        fileprivate var image: GraphicsImage

        /// The size of the image in points.
        public var size: CGSize {
            image.size
        }

        /// The distance from the top of the image to its baseline.
        public let baseline: CGFloat

        /// Replaces the colors of a template image when set.
        public var shading: Shading?
    }

    public func resolve(_ image: Image) -> ResolvedImage {
        let resolved = image.resolve(in: ImageResolutionContext(environment: storage.environment))
        return ResolvedImage(image: resolved.image, baseline: resolved.size.height - resolved.baselineOffset)
    }

    /// Draws a resolved image scaled into `rect`. Bitmap images and solid colors are drawn; vector symbols that
    /// have no bitmap form are not, and the image's orientation is ignored.
    public func draw(_ image: ResolvedImage, in rect: CGRect, style: FillStyle = FillStyle()) {
        let graphicsImage = image.image
        let tint = image.shading?.color.provider.resolve(in: storage.environment)
            ?? graphicsImage.maskColor
        withCGContext { context in
            CGContextSetShouldAntialias(context, style.isAntialiased)
            switch graphicsImage.contents {
            case let .cgImage(cgImage):
                context.translateBy(x: rect.minX, y: rect.maxY)
                context.scaleBy(x: 1, y: -1)
                let target = CGRect(origin: .zero, size: rect.size)
                if graphicsImage.isTemplate, let tint {
                    CGContextBeginTransparencyLayer(context, nil)
                    context.draw(cgImage, in: target)
                    CGContextSetBlendMode(context, .sourceIn)
                    CGContextSetFillColorWithColor(context, tint.cgColor)
                    CGContextFillRect(context, target)
                    CGContextEndTransparencyLayer(context)
                } else {
                    context.draw(cgImage, in: target)
                }
            case let .color(color):
                CGContextSetFillColorWithColor(context, color.cgColor)
                CGContextFillRect(context, rect)
            default:
                _openSwiftUIUnimplementedWarning()
            }
        }
    }
}
#endif
