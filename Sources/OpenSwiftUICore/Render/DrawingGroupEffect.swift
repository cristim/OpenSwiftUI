//
//  DrawingGroupEffect.swift
//  OpenSwiftUICore
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: 13DB74067CC303A724F4EF8CA51D6069 (SwiftUICore)

// MARK: - _DrawingGroupEffect

/// A view that composites its content directly into an image that is
/// then drawn to the final destination in a single operation.
@available(OpenSwiftUI_v1_0, *)
nonisolated public struct _DrawingGroupEffect:
    ViewModifier,
    MultiViewModifier,
    PrimitiveViewModifier,
    Equatable
{
    /// Whether the alpha channel of the content view is fully opaque.
    public var isOpaque: Bool

    /// The working color space and storage format of the image.
    public var colorMode: ColorRenderingMode

    public init(
        opaque: Bool = false,
        colorMode: ColorRenderingMode = .nonLinear
    ) {
        self.isOpaque = opaque
        self.colorMode = colorMode
    }

    nonisolated public static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        // No flattening: drawing a flattened item needs DisplayList.GraphicsRenderer, which is
        // unimplemented here (upstream #1294) and traps.
        body(_Graph(), inputs)
    }
}

@available(*, unavailable)
extension _DrawingGroupEffect: Sendable {}

// MARK: - View + drawingGroup

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Composites this view's contents into an offscreen image before final
    /// display.
    ///
    /// The content is drawn as it is: it is not flattened, and `opaque` and
    /// `colorMode` have no effect.
    nonisolated public func drawingGroup(
        opaque: Bool = false,
        colorMode: ColorRenderingMode = .nonLinear
    ) -> some View {
        modifier(_DrawingGroupEffect(opaque: opaque, colorMode: colorMode))
    }
}
