// Copyright (C) 2026 Darling contributors

#if os(macOS)
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore

@available(OpenSwiftUI_v6_0, *)
extension View {
    /// Lets the gestures of this view handle the click that activates its window.
    ///
    /// Without it, the first click in a window of an inactive app, or in one that is not the key window, only activates the window.
    /// `View/allowsWindowActivationEvents(_:)` with `false` on a view around this one takes precedence.
    @_alwaysEmitIntoClient
    nonisolated public func allowsWindowActivationEvents() -> some View {
        staticAllowsWindowActivationEvents()
    }

    @usableFromInline
    nonisolated func staticAllowsWindowActivationEvents() -> some View {
        allowsWindowActivationEvents(true)
    }

    /// Sets whether the gestures of this view handle the click that activates its window.
    ///
    /// `false` on a view around this one takes precedence over `true`.
    ///
    /// - Parameter value: Whether they do, or `nil` to do what the views around this one say.
    nonisolated public func allowsWindowActivationEvents(_ value: Bool?) -> some View {
        modifier(WindowActivationEventsModifier())
            .transformEnvironment(\.allowsWindowActivationEvents) { allows in
                allows = combinedWindowActivationEvents(outer: allows, inner: value)
            }
    }
}

/// What applies to a view with `inner` in one with `outer`.
func combinedWindowActivationEvents(outer: Bool?, inner: Bool?) -> Bool? {
    guard let inner else { return outer }
    return inner && outer != false
}

/// Tells the responders of the content what its environment says.
private struct WindowActivationEventsModifier: MultiViewModifier, PrimitiveViewModifier {
    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        var outputs = body(_Graph(), inputs)
        guard inputs.preferences.requiresViewResponders else {
            return outputs
        }
        outputs.preferences.viewResponders = Attribute(WindowActivationEventsResponderFilter(
            environment: inputs.environment,
            children: .init(outputs.preferences.viewResponders),
            responder: AllowsWindowActivationEventsResponder(inputs: inputs)
        ))
        return outputs
    }
}

private struct WindowActivationEventsResponderFilter: StatefulRule {
    @Attribute var environment: EnvironmentValues
    @OptionalAttribute var children: [ViewResponder]?
    let responder: AllowsWindowActivationEventsResponder

    typealias Value = [ViewResponder]

    func updateValue() {
        responder.value = environment.allowsWindowActivationEvents
        if let (children, changed) = $children?.changedValue(), changed {
            responder.children = children
        }
        if !hasValue {
            value = [responder]
        }
    }
}
#endif
