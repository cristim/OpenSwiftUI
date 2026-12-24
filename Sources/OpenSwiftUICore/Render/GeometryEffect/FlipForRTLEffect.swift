// Copyright (C) 2026 Lubos Dolezel

import Foundation

/// Mirrors a view horizontally when the layout direction is right-to-left.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _FlipForRTLEffect: ViewModifier {
    public var isEnabled: Bool

    @inlinable
    nonisolated public init(isEnabled: Bool) {
        self.isEnabled = isEnabled
    }

    public func body(content: Content) -> some View {
        content.modifier(LayoutDirectionMirror(isEnabled: isEnabled))
    }
}

@available(*, unavailable)
extension _FlipForRTLEffect: Sendable {}

/// Reads the environment here so that the public modifier stores only its flag.
private struct LayoutDirectionMirror: ViewModifier {
    var isEnabled: Bool
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        content.modifier(MirrorEffect(isMirrored: isEnabled && layoutDirection == .rightToLeft))
    }
}

struct MirrorEffect: GeometryEffect {
    var isMirrored: Bool

    func effectValue(size: CGSize) -> ProjectionTransform {
        guard isMirrored else { return ProjectionTransform() }
        return ProjectionTransform(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: size.width, ty: 0))
    }
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Sets whether this view mirrors its contents horizontally when the
    /// layout direction is right-to-left.
    @inlinable
    nonisolated public func flipsForRightToLeftLayoutDirection(_ enabled: Bool) -> some View {
        modifier(_FlipForRTLEffect(isEnabled: enabled))
    }
}
