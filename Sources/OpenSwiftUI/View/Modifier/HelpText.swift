// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Adds help text to the view, shown as a tooltip where the platform has one.
    ///
    /// - Parameter text: The text to use as help.
    nonisolated public func help(_ text: Text) -> some View {
        modifier(HelpModifier(text: text))
    }

    nonisolated public func help(_ text: LocalizedStringKey) -> some View {
        help(Text(text))
    }

    nonisolated public func help<S>(_ text: S) -> some View where S: StringProtocol {
        help(Text(String(text)))
    }
}

/// Keeps the help text with the view. Nothing displays it yet.
private struct HelpModifier: PrimitiveViewModifier {
    let text: Text

    nonisolated static func _makeView(
        modifier _: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        body(_Graph(), inputs)
    }

    nonisolated static func _makeViewList(
        modifier _: _GraphValue<Self>,
        inputs: _ViewListInputs,
        body: @escaping (_Graph, _ViewListInputs) -> _ViewListOutputs
    ) -> _ViewListOutputs {
        body(_Graph(), inputs)
    }
}
