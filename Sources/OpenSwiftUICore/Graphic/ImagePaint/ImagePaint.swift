//
//  ImagePaint.swift
//  OpenSwiftUICore
//
//  Darling: ImagePaint, drawn through Core Graphics (the pinned OpenSwiftUI has no image paint).

public import Foundation
public import OpenCoreGraphicsShims

// MARK: - ImagePaint

/// A shape style that fills a shape by repeating a region of an image.
///
/// You can also use ``ShapeStyle/image(_:sourceRect:scale:)`` to construct this
/// style.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct ImagePaint: PrimitiveShapeStyle {
    /// The image to be drawn.
    public var image: Image

    /// A unit-space rectangle defining how much of the source image to draw.
    ///
    /// The results are undefined if this rectangle selects areas outside the
    /// `[0, 1]` range in either axis.
    public var sourceRect: CGRect

    /// A scale factor applied to the image while being drawn.
    public var scale: CGFloat

    /// Creates a shape-filling shape style.
    ///
    /// - Parameters:
    ///   - image: The image to be drawn.
    ///   - sourceRect: A unit-space rectangle defining how much of the source
    ///     image to draw.
    ///   - scale: A scale factor applied to the image during rendering.
    public init(image: Image, sourceRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1), scale: CGFloat = 1) {
        self.image = image
        self.sourceRect = sourceRect
        self.scale = scale
    }

    public func _apply(to shape: inout _ShapeStyle_Shape) {
        guard case let .resolveStyle(name, levels) = shape.operation, !levels.isEmpty else {
            return
        }
        let paint = resolvedPaint(in: shape.environment)
        shape.stylePack[name, levels.lowerBound] = _ShapeStyle_Pack.Style(.paint(_AnyResolvedPaint(paint)))
    }

    package func resolvedPaint(in environment: EnvironmentValues) -> ImageResolvedPaint {
        let resolved = image.resolve(in: ImageResolutionContext(environment: environment)).image
        // A redacted image, for one, is a plain color.
        var color: Color.Resolved?
        if case let .color(contents) = resolved.contents {
            color = contents
        }
        return ImageResolvedPaint(
            image: resolved.render(at: resolved.size),
            color: color,
            size: resolved.size,
            orientation: resolved.bitmapOrientation,
            sourceRect: sourceRect,
            scale: scale,
            interpolation: resolved.interpolation
        )
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ShapeStyle where Self == ImagePaint {
    /// A shape style that fills a shape by repeating a region of an image.
    ///
    /// - Parameters:
    ///   - image: The image to be drawn.
    ///   - sourceRect: A unit-space rectangle defining how much of the source
    ///     image to draw.
    ///   - scale: A scale factor applied to the image during rendering.
    @_alwaysEmitIntoClient
    public static func image(
        _ image: Image,
        sourceRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1),
        scale: CGFloat = 1
    ) -> ImagePaint {
        ImagePaint(image: image, sourceRect: sourceRect, scale: scale)
    }
}

// MARK: - ImageResolvedPaint

/// An ImagePaint with its image resolved to a bitmap.
package struct ImageResolvedPaint: ResolvedPaint {
    package var image: CGImage?
    /// Fills the shape instead, when the contents of the image are a color.
    package var color: Color.Resolved? = nil
    /// The size of the whole image in points, after its orientation is applied.
    package var size: CGSize
    package var orientation: Image.Orientation
    package var sourceRect: CGRect
    package var scale: CGFloat
    package var interpolation: Image.Interpolation = .low
    package var opacity: Float = 1

    package var isClear: Bool {
        (image == nil && color?.isClear != false) || opacity == 0 || sourceRect.standardized.isEmpty
    }
    package static var leafProtobufTag: CodableResolvedPaint.Tag? { nil }
    package func encode(to encoder: inout ProtobufEncoder) throws {}

    package static func == (lhs: ImageResolvedPaint, rhs: ImageResolvedPaint) -> Bool {
        lhs.image === rhs.image && lhs.color == rhs.color && lhs.interpolation == rhs.interpolation
            && lhs.size == rhs.size && lhs.orientation == rhs.orientation
            && lhs.sourceRect == rhs.sourceRect && lhs.scale == rhs.scale && lhs.opacity == rhs.opacity
    }

    // As GradientPaint: drawn by the shape layer and the offscreen renderer through a CGContext.
    package func draw(path: Path, style: PathDrawingStyle, in context: GraphicsContext, bounds: CGRect?) {
        _openSwiftUIUnimplementedFailure()
    }
}
