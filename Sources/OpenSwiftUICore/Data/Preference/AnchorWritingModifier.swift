//
//  AnchorWritingModifier.swift
//  OpenSwiftUICore
//
//  Status: Complete
//  GUESS: the stored properties and initializer of _AnchorWritingModifier;
//  only its name and that it has two generic parameters are known.

import OpenAttributeGraphShims
import OpenCoreGraphicsShims

// MARK: - _AnchorWritingModifier

/// A modifier that sets a preference to a value made from an anchor in the
/// coordinate space of the content.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _AnchorWritingModifier<AnchorValue, Key>: ViewModifier, MultiViewModifier, PrimitiveViewModifier where Key: PreferenceKey {
    public typealias Body = Never

    public var anchor: Anchor<AnchorValue>.Source

    public var transform: (Anchor<AnchorValue>) -> Key.Value

    @inlinable
    public init(anchor: Anchor<AnchorValue>.Source, transform: @escaping (Anchor<AnchorValue>) -> Key.Value) {
        self.anchor = anchor
        self.transform = transform
    }

    nonisolated public static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        var newInputs = inputs
        newInputs.preferences.remove(Key.self)
        var outputs = body(_Graph(), newInputs)
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: Key.self,
            value: Attribute(AnchorPreference(
                modifier: modifier.value,
                position: inputs.animatedPosition(),
                size: inputs.animatedCGSize(),
                transform: inputs.transform
            ))
        )
        return outputs
    }
}

@available(*, unavailable)
extension _AnchorWritingModifier: Sendable {}

// MARK: - AnchorPreference

private struct AnchorPreference<AnchorValue, Key>: Rule, AsyncAttribute where Key: PreferenceKey {
    @Attribute var modifier: _AnchorWritingModifier<AnchorValue, Key>
    @Attribute var position: ViewOrigin
    @Attribute var size: CGSize
    @Attribute var transform: ViewTransform

    var value: Key.Value {
        let anchor = modifier.anchor.prepare(
            geometry: AnchorGeometry(
                position: $position,
                size: $size,
                transform: $transform
            )
        )
        return $modifier.syncMainIfReferences { modifier in
            withObservation {
                modifier.transform(anchor)
            }
        }
    }
}

// MARK: - View + anchorPreference

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Sets a value for the specified preference key, the value is a function
    /// of a geometry value tied to the current coordinate space, allowing
    /// readers of the value to convert the geometry to their local
    /// coordinates.
    ///
    /// - Parameters:
    ///   - key: The preference key type.
    ///   - value: The geometry value in the current coordinate space.
    ///   - transform: The function to produce the preference value.
    ///
    /// - Returns: A new version of the view that writes the preference.
    nonisolated public func anchorPreference<A, K>(
        key _: K.Type = K.self,
        value: Anchor<A>.Source,
        transform: @escaping (Anchor<A>) -> K.Value
    ) -> some View where K: PreferenceKey {
        modifier(_AnchorWritingModifier<A, K>(anchor: value, transform: transform))
    }
}
