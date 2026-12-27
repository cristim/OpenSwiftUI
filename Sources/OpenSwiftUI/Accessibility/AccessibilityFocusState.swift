//
//  AccessibilityFocusState.swift
//  OpenSwiftUI

import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly) public import OpenSwiftUICore

/// A value that follows the focus of an assistive technology such as VoiceOver, and moves it when it is set.
@available(OpenSwiftUI_v3_0, *)
@frozen
@propertyWrapper
public struct AccessibilityFocusState<Value>: DynamicProperty where Value: Hashable {
    @frozen
    @propertyWrapper
    public struct Binding {
        fileprivate var focus: FocusState<Value>.Binding

        public var wrappedValue: Value {
            get { focus.wrappedValue }
            nonmutating set { focus.wrappedValue = newValue }
        }

        public var projectedValue: Binding { self }
    }

    // Clients store and copy this type inline: the types and the order of the stored properties are binary interface.
    // `technologies` is always nil: `init(for:)`, which limits the state to some technologies, does not exist yet.
    private var technologies: AccessibilityTechnologies?
    private var value: Value
    private var location: AnyLocation<Value>?
    private var resetValue: Value

    fileprivate var focus: FocusState<Value> {
        get { FocusState(value: value, location: location, resetValue: resetValue) }
        set {
            value = newValue.value
            location = newValue.location
            resetValue = newValue.resetValue
        }
    }

    /// Creates a state that tells whether the focus is on the view that uses it.
    public init() where Value == Bool {
        value = false
        resetValue = false
    }

    /// Creates a state that holds the value of the focused view, or `nil` when the focus is elsewhere.
    public init<T>() where Value == T?, T: Hashable {
        value = nil
        resetValue = nil
    }

    public var wrappedValue: Value {
        get { focus.wrappedValue }
        nonmutating set { focus.wrappedValue = newValue }
    }

    public var projectedValue: Binding { Binding(focus: focus.projectedValue) }

    public static func _makeProperty<V>(
        in buffer: inout _DynamicPropertyBuffer,
        container: _GraphValue<V>,
        fieldOffset: Int,
        inputs: inout _GraphInputs
    ) {
        let signal = Attribute(value: ())
        let box = AccessibilityFocusStatePropertyBox(focus: FocusStatePropertyBox<Value>(signal: WeakAttribute(signal)))
        buffer.append(box, fieldOffset: fieldOffset)
        addTreeValue(signal, as: Value.self, at: fieldOffset, in: V.self, flags: .stateSignal)
    }
}

private struct AccessibilityFocusStatePropertyBox<Value: Hashable>: DynamicPropertyBox {
    var focus: FocusStatePropertyBox<Value>

    func destroy() { focus.destroy() }

    mutating func reset() { focus.reset() }

    mutating func update(property: inout AccessibilityFocusState<Value>, phase: _GraphInputs.Phase) -> Bool {
        focus.update(property: &property.focus, phase: phase)
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Ties the focus of an assistive technology on this view to a Boolean state.
    nonisolated public func accessibilityFocused(_ condition: AccessibilityFocusState<Bool>.Binding) -> some View {
        accessibilityFocus(condition.focus.focusRequest(matching: true))
    }

    /// Ties the focus of an assistive technology on this view to one value of a state.
    nonisolated public func accessibilityFocused<Value: Hashable>(
        _ binding: AccessibilityFocusState<Value>.Binding,
        equals value: Value
    ) -> some View {
        accessibilityFocus(binding.focus.focusRequest(matching: value))
    }

    nonisolated private func accessibilityFocus(_ request: FocusRequest?) -> some View {
        let observed = ObservedFocusRequest(
            location: request?.location, value: request?.value, requested: request?.requested ?? false
        )
        let announce = {
            #if os(macOS)
            if let request, request.requested { announceAccessibilityFocus(request) }
            #endif
        }
        let release = {
            #if os(macOS)
            if let request { releaseAccessibilityFocus(request) }
            #endif
        }
        // onChange(of:initial:) needs v5. This is what it is made of, and it runs the closure of the new view.
        return attaching(AccessibilityAttachment(focusRequests: request.map { [$0] } ?? []))
            .modifier(_ValueActionModifier2(value: observed) { _, _ in announce() })
            .modifier(_AppearanceActionModifier(appear: announce, disappear: release))
    }
}

/// What tells that a view has to move the focus: its target can change together with the state.
private struct ObservedFocusRequest: Equatable {
    var location: ObjectIdentifier?
    var value: AnyHashable?
    var requested: Bool
}
