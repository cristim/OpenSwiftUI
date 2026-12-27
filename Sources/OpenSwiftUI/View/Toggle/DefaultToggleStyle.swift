// Copyright (C) 2026 Lubos Dolezel

@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore

/// The default toggle style.
///
/// You can also use ``ToggleStyle/automatic`` to construct this style.
@available(OpenSwiftUI_v1_0, *)
public struct DefaultToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        Toggle(toggleState: configuration.stateBinding) {
            configuration.label
        }
        #if os(macOS)
        .modifier(ToggleStyleModifier(style: .button).requiring(ToolbarStyleContext.self))
        .modifier(ToggleStyleModifier(style: .switch).requiring(GroupedFormStyleContext.self))
        .toggleStyle(.checkbox)
        #else
        .toggleStyle(.switch)
        #endif
    }
}

@available(*, unavailable)
extension DefaultToggleStyle: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension ToggleStyle where Self == DefaultToggleStyle {
    /// The default toggle style.
    ///
    /// On macOS a toggle is a checkbox, in a grouped form a switch, and in a toolbar a button.
    @_alwaysEmitIntoClient
    @MainActor
    @preconcurrency
    public static var automatic: DefaultToggleStyle { .init() }
}
