//
//  SearchFocus.swift
//  OpenSwiftUI

public import OpenSwiftUICore

/// Apart from `focusRequest`, which the fields in the content serve.
private struct SearchFocusRequestKey: EnvironmentKey {
    static var defaultValue: FocusRequest? { nil }
}

extension EnvironmentValues {
    var searchFocusRequest: FocusRequest? {
        get { self[SearchFocusRequestKey.self] }
        set { self[SearchFocusRequestKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v6_0, *)
extension View {
    /// Reads and sets the focus of the search field through a Boolean binding.
    nonisolated public func searchFocused(_ binding: FocusState<Bool>.Binding) -> some View {
        environment(\.searchFocusRequest, binding.focusRequest(matching: true))
    }

    /// Associates the search field with a value in a shared focus state.
    nonisolated public func searchFocused<Value>(
        _ binding: FocusState<Value>.Binding, equals value: Value
    ) -> some View where Value: Hashable {
        environment(\.searchFocusRequest, binding.focusRequest(matching: value))
    }
}
