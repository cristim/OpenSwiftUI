// Copyright (C) 2026 Darling contributors

import OpenAttributeGraphShims
public import OpenCoreGraphicsShims

// MARK: - VisualEffect

/// A change to how a view looks that leaves the layout of the views around it alone.
///
/// Because an effect takes no part in layout, it can depend on the geometry
/// that layout produced. The closure of ``View/visualEffect(_:)`` receives that
/// geometry, and builds an effect from the ``EmptyVisualEffect`` it is given:
///
///     ContentRow()
///         .visualEffect { content, geometry in
///             content.opacity(geometry.frame(in: .global).minY < 0 ? 0.5 : 1)
///         }
///
/// Don't conform your own types to this protocol.
@available(OpenSwiftUI_v5_0, *)
public protocol VisualEffect: Animatable, Sendable {
    /// Makes the outputs of the view that `body` makes, with the effect applied.
    nonisolated static func _makeVisualEffect(
        effect: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs
}

// MARK: - EmptyVisualEffect

/// The effect that other effects are added to. On its own it changes nothing.
@available(OpenSwiftUI_v5_0, *)
public struct EmptyVisualEffect: VisualEffect {
    public typealias AnimatableData = EmptyAnimatableData

    public init() {}

    nonisolated public static func _makeVisualEffect(
        effect: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        body(_Graph(), inputs)
    }
}

// MARK: - ModifiedContent + VisualEffect

@available(OpenSwiftUI_v5_0, *)
extension ModifiedContent: VisualEffect where Content: VisualEffect, Modifier: VisualEffect {
    nonisolated public static func _makeVisualEffect(
        effect: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        Modifier._makeVisualEffect(
            effect: effect[offset: { .of(&$0.modifier) }],
            inputs: inputs
        ) {
            Content._makeVisualEffect(
                effect: effect[offset: { .of(&$0.content) }],
                inputs: $1,
                body: body
            )
        }
    }
}

// MARK: - ModifierVisualEffect

/// Applies the view modifier of an effect as a visual effect.
private struct ModifierVisualEffect<Base>: VisualEffect where Base: ViewModifier & Animatable & Sendable {
    var base: Base

    var animatableData: Base.AnimatableData {
        get { base.animatableData }
        set { base.animatableData = newValue }
    }

    nonisolated static func _makeVisualEffect(
        effect: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        Base._makeView(modifier: effect[offset: { .of(&$0.base) }], inputs: inputs, body: body)
    }
}

@available(OpenSwiftUI_v5_0, *)
extension VisualEffect {
    /// Moves the view by the given distances.
    ///
    /// - Parameters:
    ///   - x: The horizontal distance.
    ///   - y: The vertical distance.
    ///
    /// - Returns: This effect, followed by the offset.
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some VisualEffect {
        ModifiedContent(
            content: self,
            modifier: ModifierVisualEffect(base: _OffsetEffect(offset: CGSize(width: x, height: y)))
        )
    }

    /// Makes the view transparent.
    ///
    /// The opacity multiplies with that of earlier effects.
    ///
    /// - Parameter opacity: A value from 0, fully transparent, to 1, fully opaque.
    ///
    /// - Returns: This effect, followed by the change of opacity.
    public func opacity(_ opacity: Double) -> some VisualEffect {
        ModifiedContent(
            content: self,
            modifier: ModifierVisualEffect(base: _OpacityEffect(opacity: opacity))
        )
    }
}

// MARK: - View + visualEffect

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Applies effects that can depend on the size and position of this view.
    ///
    /// The example moves a view down by its own height, whatever that is:
    ///
    ///     Text("Hello")
    ///         .visualEffect { content, geometry in
    ///             content.offset(y: geometry.size.height)
    ///         }
    ///
    /// The geometry is that of the view without the effect. The closure runs
    /// again when the geometry it reads changes, and it can run on any thread.
    ///
    /// - Parameter effect: A closure that adds effects to its first argument and
    ///   returns the result. Its second argument is the geometry of this view.
    ///
    /// - Returns: A view with the effects applied.
    nonisolated public func visualEffect(
        _ effect: @escaping @Sendable (EmptyVisualEffect, GeometryProxy) -> some VisualEffect
    ) -> some View {
        modifier(VisualEffectModifier(effect: effect))
    }
}

// MARK: - VisualEffectModifier

private struct VisualEffectModifier<Effect>: MultiViewModifier, PrimitiveViewModifier where Effect: VisualEffect {
    let effect: @Sendable (EmptyVisualEffect, GeometryProxy) -> Effect

    nonisolated init(effect: @escaping @Sendable (EmptyVisualEffect, GeometryProxy) -> Effect) {
        self.effect = effect
    }

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        guard inputs.needsGeometry else {
            return body(_Graph(), inputs)
        }
        let effect = Attribute(
            ResolvedVisualEffect(
                modifier: modifier.value,
                size: inputs.size,
                position: inputs.position,
                transform: inputs.transform,
                environment: inputs.environment,
                safeAreaInsets: inputs.safeAreaInsets,
                seed: .zero
            )
        )
        return Effect._makeVisualEffect(effect: _GraphValue(effect), inputs: inputs, body: body)
    }
}

// MARK: - ResolvedVisualEffect

private struct ResolvedVisualEffect<Effect>: StatefulRule, AsyncAttribute where Effect: VisualEffect {
    @Attribute var modifier: VisualEffectModifier<Effect>
    @Attribute var size: ViewSize
    @Attribute var position: ViewOrigin
    @Attribute var transform: ViewTransform
    @Attribute var environment: EnvironmentValues
    @OptionalAttribute var safeAreaInsets: SafeAreaInsets?
    var seed: UInt32

    typealias Value = Effect

    mutating func updateValue() {
        seed.unsafeIncrement()
        let proxy = GeometryProxy(
            owner: attribute.identifier,
            size: $size,
            environment: $environment,
            transform: $transform,
            position: $position,
            safeAreaInsets: $safeAreaInsets,
            seed: seed
        )
        let effect = modifier.effect
        value = withObservation {
            effect(EmptyVisualEffect(), proxy)
        }
    }
}
