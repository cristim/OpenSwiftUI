// Copyright (C) 2026 Lubos Dolezel

public import Foundation

// MARK: - _ColorMultiplyEffect

/// An effect that multiplies a view's colors by one color.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _ColorMultiplyEffect: EnvironmentalModifier, Equatable {
    public var color: Color

    @inlinable
    public init(color: Color) {
        self.color = color
    }

    public func resolve(in environment: EnvironmentValues) -> _ColorMultiplyEffect._Resolved {
        _Resolved(color: color.resolve(in: environment))
    }

    @available(OpenSwiftUI_v4_0, *)
    public static var _requiresMainThread: Bool {
        false
    }

    // MARK: - _Resolved

    // GUESS: modelled on _ShadowEffect; only the outer type's name is known to be exported.
    public struct _Resolved: RendererEffect {
        package var color: Color.Resolved

        public typealias AnimatableData = Color.Resolved.AnimatableData

        public var animatableData: AnimatableData {
            get { color.animatableData }
            set { color.animatableData = newValue }
        }

        package func effectValue(size: CGSize) -> DisplayList.Effect {
            .filter(.colorMultiply(color))
        }

        public typealias Body = Never
    }

    nonisolated public static func == (a: _ColorMultiplyEffect, b: _ColorMultiplyEffect) -> Bool {
        a.color == b.color
    }

    public typealias Body = Never

    public typealias ResolvedModifier = _ColorMultiplyEffect._Resolved
}

@available(*, unavailable)
extension _ColorMultiplyEffect: Sendable {}

@available(*, unavailable)
extension _ColorMultiplyEffect._Resolved: Sendable {}

// MARK: - View + colorMultiply

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Multiplies the colors of this view by `color`; white leaves the view as it is.
    @inlinable
    nonisolated public func colorMultiply(_ color: Color) -> some View {
        modifier(_ColorMultiplyEffect(color: color))
    }
}
