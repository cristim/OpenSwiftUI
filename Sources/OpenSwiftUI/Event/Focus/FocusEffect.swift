// Copyright (C) 2026 Darling contributors
//
// focusEffectDisabled(_:), the modifier that turns off the default focus effect.

import OpenSwiftUICore

private struct FocusEffectDisabledKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var focusEffectDisabled: Bool {
        get { self[FocusEffectDisabledKey.self] }
        set { self[FocusEffectDisabledKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Adds a condition that controls whether this view allows the default focus effect.
    nonisolated public func focusEffectDisabled(_ disabled: Bool = true) -> some View {
        environment(\.focusEffectDisabled, disabled)
    }
}
