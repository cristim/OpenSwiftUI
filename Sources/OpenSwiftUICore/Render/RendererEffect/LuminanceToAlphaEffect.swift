// Copyright (C) 2026 Lubos Dolezel

public import Foundation

// MARK: - _LuminanceToAlphaEffect

/// An effect that turns the luminance of a view's colors into opacity.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _LuminanceToAlphaEffect: RendererEffect, Equatable {
    @inlinable
    public init() {}

    package func effectValue(size: CGSize) -> DisplayList.Effect {
        .filter(.luminanceToAlpha)
    }

    nonisolated public static func == (a: _LuminanceToAlphaEffect, b: _LuminanceToAlphaEffect) -> Bool {
        true
    }
}

// MARK: - View + luminanceToAlpha

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Makes this view a mask: dark areas become transparent and bright areas opaque black.
    @inlinable
    nonisolated public func luminanceToAlpha() -> some View {
        modifier(_LuminanceToAlphaEffect())
    }
}
