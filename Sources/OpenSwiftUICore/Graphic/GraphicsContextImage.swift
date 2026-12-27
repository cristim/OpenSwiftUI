// Copyright (C) 2026 Lubos Dolezel

#if canImport(CoreGraphics)
public import CoreGraphics
import OpenSwiftUI_SPI

#if OPENSWIFTUI_DARLING
// Darling's CoreGraphics has these only as C functions; the names are those of macOS.
private extension CGContext {
    func setShouldAntialias(_ shouldAntialias: Bool) { CGContextSetShouldAntialias(self, shouldAntialias) }
    func setBlendMode(_ mode: CGBlendMode) { CGContextSetBlendMode(self, mode) }
    func setFillColor(_ color: CGColor) { CGContextSetFillColorWithColor(self, color) }
    func fill(_ rect: CGRect) { CGContextFillRect(self, rect) }
    func beginTransparencyLayer(auxiliaryInfo: CFDictionary?) { CGContextBeginTransparencyLayer(self, auxiliaryInfo) }
    func endTransparencyLayer() { CGContextEndTransparencyLayer(self) }
}
#endif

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
        let tint = image.shading ?? graphicsImage.maskColor.map { .color(Color($0)) }
        withCGContext { context in
            context.setShouldAntialias(style.isAntialiased)
            switch graphicsImage.contents {
            case let .cgImage(cgImage):
                func drawImage() {
                    context.saveGState()
                    context.translateBy(x: rect.minX, y: rect.maxY)
                    context.scaleBy(x: 1, y: -1)
                    context.draw(cgImage, in: CGRect(origin: .zero, size: rect.size))
                    context.restoreGState()
                }
                if graphicsImage.isTemplate, let tint {
                    context.beginTransparencyLayer(auxiliaryInfo: nil)
                    drawImage()
                    context.setBlendMode(.sourceIn)
                    tint.fill(CGPath(rect: rect, transform: nil), style: style, in: context, environment: storage.environment)
                    context.endTransparencyLayer()
                } else {
                    drawImage()
                }
            case let .color(color):
                context.setFillColor(color.cgColor)
                context.fill(rect)
            default:
                _openSwiftUIUnimplementedWarning()
            }
        }
    }
}
#endif
