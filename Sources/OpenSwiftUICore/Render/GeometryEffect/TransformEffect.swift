// Copyright (C) 2026 Darling contributors

public import OpenCoreGraphicsShims

// MARK: - _TransformEffect

/// Applies an affine transform to a view, relative to its top leading corner.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _TransformEffect: GeometryEffect, Equatable {
    public var transform: CGAffineTransform

    @inlinable
    nonisolated public init(transform: CGAffineTransform) {
        self.transform = transform
    }

    public func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(transform)
    }
}

// MARK: - View + transformEffect

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Applies an affine transform to the drawn output of this view.
    ///
    /// The transform can move, scale, rotate, and skew the view. It works from
    /// the top leading corner of the view and doesn't change the space that the
    /// view takes up in its container. In this example the border stays where
    /// the text would be without the transform:
    ///
    ///     Text("Slanted")
    ///         .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.3, d: 1, tx: 0, ty: 0))
    ///         .border(Color.gray)
    ///
    /// - Parameter transform: The transform to apply to the view.
    ///
    /// - Returns: A view that draws this view through `transform`.
    @inlinable
    nonisolated public func transformEffect(_ transform: CGAffineTransform) -> some View {
        modifier(_TransformEffect(transform: transform))
    }
}
