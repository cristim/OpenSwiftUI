// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

struct InteractiveDismissDisabledKey: PreferenceKey {
    static var defaultValue: Bool { false }

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue() || value
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Keeps the user from dismissing the presentation that contains this view.
    nonisolated public func interactiveDismissDisabled(_ isDisabled: Bool = true) -> some View {
        transformPreference(InteractiveDismissDisabledKey.self) { value in
            value = value || isDisabled
        }
    }
}
