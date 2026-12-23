// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// A toggle style that displays a button with the label of the toggle. The button is filled while the toggle is on.
@available(OpenSwiftUI_v3_0, *)
public struct ButtonToggleStyle: ToggleStyle {
    nonisolated public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        BorderedButtonSurface(
            label: configuration.label,
            role: nil,
            action: { configuration.stateBinding.wrappedValue.toggle() },
            prominent: configuration.isOn
        )
    }
}

@available(*, unavailable)
extension ButtonToggleStyle: Sendable {}

@available(OpenSwiftUI_v3_0, *)
extension ToggleStyle where Self == ButtonToggleStyle {
    @_alwaysEmitIntoClient
    @MainActor
    @preconcurrency
    public static var button: ButtonToggleStyle { .init() }
}
