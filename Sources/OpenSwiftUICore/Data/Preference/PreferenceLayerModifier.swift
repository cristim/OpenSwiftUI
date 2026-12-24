//
//  PreferenceLayerModifier.swift
//  OpenSwiftUICore
//
//  Status: Complete
//  GUESS: the stored property and initializer of _OverlayPreferenceModifier
//  and _BackgroundPreferenceModifier; only their names are known.

import OpenAttributeGraphShims

// MARK: - _OverlayPreferenceModifier

/// A modifier that layers a view, made from a preference value of the primary
/// content, in front of that content.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _OverlayPreferenceModifier<Key, Content>: ViewModifier, MultiViewModifier, PrimitiveViewModifier where Key: PreferenceKey, Content: View {
    public typealias Body = Never

    public var transform: (Key.Value) -> Content

    @inlinable
    public init(key: Key.Type = Key.self, transform: @escaping (Key.Value) -> Content) {
        self.transform = transform
    }

    nonisolated public static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        makePreferenceLayerView(
            key: Key.self,
            transform: modifier.value[offset: { .of(&$0.transform) }],
            alignment: nil,
            inputs: inputs,
            body: body,
            flipOrder: false
        )
    }
}

@available(*, unavailable)
extension _OverlayPreferenceModifier: Sendable {}

// MARK: - _BackgroundPreferenceModifier

/// A modifier that layers a view, made from a preference value of the primary
/// content, behind that content.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _BackgroundPreferenceModifier<Key, Content>: ViewModifier, MultiViewModifier, PrimitiveViewModifier where Key: PreferenceKey, Content: View {
    public typealias Body = Never

    public var transform: (Key.Value) -> Content

    @inlinable
    public init(key: Key.Type = Key.self, transform: @escaping (Key.Value) -> Content) {
        self.transform = transform
    }

    nonisolated public static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        makePreferenceLayerView(
            key: Key.self,
            transform: modifier.value[offset: { .of(&$0.transform) }],
            alignment: nil,
            inputs: inputs,
            body: body,
            flipOrder: true
        )
    }
}

@available(*, unavailable)
extension _BackgroundPreferenceModifier: Sendable {}

// MARK: - AlignedPreferenceLayerModifier

private protocol PreferenceLayerOrder {
    static var isBackground: Bool { get }
}

private enum OverlayOrder: PreferenceLayerOrder {
    static var isBackground: Bool { false }
}

private enum BackgroundOrder: PreferenceLayerOrder {
    static var isBackground: Bool { true }
}

private struct AlignedPreferenceLayerModifier<Order, Key, Content>: ViewModifier, MultiViewModifier, PrimitiveViewModifier where Order: PreferenceLayerOrder, Key: PreferenceKey, Content: View {
    var alignment: Alignment
    var transform: (Key.Value) -> Content

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        makePreferenceLayerView(
            key: Key.self,
            transform: modifier.value[offset: { .of(&$0.transform) }],
            alignment: modifier.value[offset: { .of(&$0.alignment) }],
            inputs: inputs,
            body: body,
            flipOrder: Order.isBackground
        )
    }
}

// MARK: - View + preference layers

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Reads the specified preference value from the view, using it to
    /// produce a second view that is applied as an overlay to the original
    /// view.
    ///
    /// The overlay is centered on the view.
    ///
    /// - Parameters:
    ///   - key: The preference key type whose value is to be read.
    ///   - transform: A function that produces the overlay from the preference
    ///     value of this view, or the default value if it sets none.
    ///
    /// - Returns: A view that layers a second view in front of this view.
    @inlinable
    nonisolated public func overlayPreferenceValue<Key, T>(
        _ key: Key.Type = Key.self,
        @ViewBuilder _ transform: @escaping (Key.Value) -> T
    ) -> some View where Key: PreferenceKey, T: View {
        modifier(_OverlayPreferenceModifier<Key, T>(transform: transform))
    }

    /// Reads the specified preference value from the view, using it to
    /// produce a second view that is applied as the background of the original
    /// view.
    ///
    /// The background is centered on the view.
    ///
    /// - Parameters:
    ///   - key: The preference key type whose value is to be read.
    ///   - transform: A function that produces the background from the
    ///     preference value of this view, or the default value if it sets none.
    ///
    /// - Returns: A view that layers a second view behind this view.
    @inlinable
    nonisolated public func backgroundPreferenceValue<Key, T>(
        _ key: Key.Type = Key.self,
        @ViewBuilder _ transform: @escaping (Key.Value) -> T
    ) -> some View where Key: PreferenceKey, T: View {
        modifier(_BackgroundPreferenceModifier<Key, T>(transform: transform))
    }
}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Reads the specified preference value from the view, using it to
    /// produce a second view that is applied as an overlay to the original
    /// view.
    ///
    /// - Parameters:
    ///   - key: The preference key type whose value is to be read.
    ///   - alignment: The alignment of the overlay relative to this view.
    ///   - transform: A function that produces the overlay from the preference
    ///     value of this view, or the default value if it sets none.
    ///
    /// - Returns: A view that layers a second view in front of this view.
    nonisolated public func overlayPreferenceValue<K, V>(
        _ key: K.Type,
        alignment: Alignment = .center,
        @ViewBuilder _ transform: @escaping (K.Value) -> V
    ) -> some View where K: PreferenceKey, V: View {
        modifier(AlignedPreferenceLayerModifier<OverlayOrder, K, V>(
            alignment: alignment,
            transform: transform
        ))
    }

    /// Reads the specified preference value from the view, using it to
    /// produce a second view that is applied as the background of the original
    /// view.
    ///
    /// - Parameters:
    ///   - key: The preference key type whose value is to be read.
    ///   - alignment: The alignment of the background relative to this view.
    ///   - transform: A function that produces the background from the
    ///     preference value of this view, or the default value if it sets none.
    ///
    /// - Returns: A view that layers a second view behind this view.
    nonisolated public func backgroundPreferenceValue<K, V>(
        _ key: K.Type,
        alignment: Alignment = .center,
        @ViewBuilder _ transform: @escaping (K.Value) -> V
    ) -> some View where K: PreferenceKey, V: View {
        modifier(AlignedPreferenceLayerModifier<BackgroundOrder, K, V>(
            alignment: alignment,
            transform: transform
        ))
    }
}

// MARK: - makePreferenceLayerView

private func makePreferenceLayerView<Key, Content>(
    key: Key.Type,
    transform: Attribute<(Key.Value) -> Content>,
    alignment: Attribute<Alignment>?,
    inputs: _ViewInputs,
    body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs,
    flipOrder: Bool
) -> _ViewOutputs where Key: PreferenceKey, Content: View {
    var inputs = inputs
    inputs.base.pushStableIndex(0)
    var primaryInputs = inputs
    primaryInputs.preferences.add(Key.self)
    let primaryOutputs = body(_Graph(), primaryInputs)
    let content = Attribute(PreferenceLayerContent<Key, Content>(
        transform: transform,
        preference: .init(primaryOutputs[Key.self])
    ))
    // The layer gets the original inputs: its own value for the key is only
    // needed when something outside asks for it.
    let secondaryOutputs = makeSecondaryLayer(
        secondaryLayer: content,
        alignment: alignment,
        primaryOutputs: primaryOutputs,
        inputs: inputs
    )
    return combineSecondaryLayer(
        primaryOutputs: primaryOutputs,
        secondaryOutputs: secondaryOutputs,
        keys: inputs.preferences.keys,
        flipOrder: flipOrder
    )
}

// MARK: - PreferenceLayerContent

private struct PreferenceLayerContent<Key, Content>: Rule, AsyncAttribute where Key: PreferenceKey, Content: View {
    @Attribute var transform: (Key.Value) -> Content
    @OptionalAttribute var preference: Key.Value?

    var value: Content {
        let preference = preference ?? Key.defaultValue
        return $transform.syncMainIfReferences { transform in
            withClientObservation {
                transform(preference)
            }
        }
    }
}
