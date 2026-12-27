// Copyright (C) 2026 Darling contributors

#if canImport(CoreGraphics)
import CoreGraphics
import OpenSwiftUI_SPI

// Darling's CoreGraphics has these only as C functions.
private extension CGContext {
    #if OPENSWIFTUI_DARLING
    func setShouldAntialias(_ shouldAntialias: Bool) { CGContextSetShouldAntialias(self, shouldAntialias) }
    func beginPath() { CGContextBeginPath(self) }
    var clipBounds: CGRect { CGContextGetClipBoundingBox(self) }
    #else
    var clipBounds: CGRect { boundingBoxOfClipPath }
    #endif
}

private extension CGPath {
    func withoutOverlaps(using rule: CGPathFillRule) -> CGPath {
        #if OPENSWIFTUI_DARLING
        CGPathCreateCopyByNormalizing(self, rule == .evenOdd) ?? self
        #else
        normalized(using: rule)
        #endif
    }
}

@available(OpenSwiftUI_v3_0, *)
extension GraphicsContext {
    /// Limits the content that you draw afterward to a shape.
    ///
    /// The context draws inside the intersection of all the shapes that you
    /// add. The path is in the coordinate space that the context has when you
    /// call this method; a later change of the transform doesn't move it.
    ///
    /// - Parameters:
    ///   - path: The outline of the shape.
    ///   - style: The fill rule and the antialiasing of the shape.
    ///   - options: Use ``ClipOptions/inverse`` to draw outside the shape
    ///     instead of inside it.
    public mutating func clip(
        to path: Path,
        style: FillStyle = FillStyle(),
        options: ClipOptions = ClipOptions()
    ) {
        let isInverse = options.contains(.inverse)
        // There is nothing to leave out. The CGPath of an empty path is a null rectangle, which has no inverse.
        guard !isInverse || !path.isEmpty else { return }
        makeStorageUnique()
        storage.clips.append(ClipShape(path.applying(transform), style: style, isInverse: isInverse))
    }

    /// A shape that limits drawing, in the coordinates that the context has without its transform.
    struct ClipShape {
        private let path: CGPath
        private let rule: CGPathFillRule
        private let isAntialiased: Bool
        private let isInverse: Bool

        init(_ path: Path, style: FillStyle, isInverse: Bool) {
            let rule: CGPathFillRule = style.isEOFilled ? .evenOdd : .winding
            // Together with a rectangle around it, a path that doesn't overlap itself is inverted by the even-odd rule.
            self.path = isInverse ? path.cgPath.withoutOverlaps(using: rule) : path.cgPath
            self.rule = isInverse ? .evenOdd : rule
            self.isInverse = isInverse
            isAntialiased = style.isAntialiased
        }

        func apply(to context: CGContext) {
            context.beginPath()
            if isInverse {
                context.addPath(CGPath(rect: context.clipBounds.insetBy(dx: -1, dy: -1), transform: nil))
            }
            context.addPath(path)
            context.setShouldAntialias(isAntialiased)
            context.clip(using: rule)
            context.setShouldAntialias(true)
        }
    }
}
#endif
