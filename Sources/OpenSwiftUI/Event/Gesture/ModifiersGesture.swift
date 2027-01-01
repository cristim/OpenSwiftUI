//
//  ModifiersGesture.swift
//  OpenSwiftUI

@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore

// MARK: - Gesture + modifiers

@available(OpenSwiftUI_v1_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension Gesture {
    /// Requires modifier keys to be held for the gesture to be recognized.
    ///
    /// The keys have to be held when the press begins. Releasing them later
    /// doesn't end the gesture. Other keys may be held as well.
    ///
    ///     Rectangle()
    ///         .gesture(TapGesture().modifiers(.command).onEnded { extendSelection() })
    ///
    /// - Parameter modifiers: The modifier keys that are required.
    public func modifiers(_ modifiers: EventModifiers) -> _ModifiersGesture<Self> {
        _ModifiersGesture(content: self, requiredModifiers: modifiers)
    }
}

// MARK: - _ModifiersGesture

/// A gesture that is recognized only while modifier keys are held.
@available(OpenSwiftUI_v1_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct _ModifiersGesture<Content>: PrimitiveGesture, PubliclyPrimitiveGesture, Gesture where Content: Gesture {
    public typealias Value = Content.Value

    var content: Content
    var requiredModifiers: EventModifiers

    nonisolated public static func _makeGesture(
        gesture: _GraphValue<_ModifiersGesture<Content>>,
        inputs: _GestureInputs
    ) -> _GestureOutputs<Content.Value> {
        makeGesture(gesture: gesture, inputs: inputs)
    }

    package var internalBody: some Gesture<Content.Value> {
        let required = requiredModifiers
        var filtered = content.eventFilter(forType: MouseEvent.self) { event in
            // Only a press is refused: a sequence hands a running press over without one, and macOS lets that pass.
            event.phase != .began || event.modifiers.isSuperset(of: required)
        }
        // Once accepted, later presses of the same gesture pass too.
        filtered.modifier.judgesFirstMouseEventOnly = true
        return filtered
    }

    public typealias Body = Never
}

@available(*, unavailable)
extension _ModifiersGesture: Sendable {}
