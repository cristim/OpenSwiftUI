import OpenSwiftUICore

/// Defines the appearance and behavior of a text field.
@available(OpenSwiftUI_v1_0, *)
@MainActor
@preconcurrency
public protocol TextFieldStyle {
    associatedtype _Body: View = TextField<_TextFieldStyleLabel>

    typealias _Label = _TextFieldStyleLabel

    @ViewBuilder
    func _body(configuration: TextField<_TextFieldStyleLabel>) -> _Body
}

/// The label of the text field that is handed to a text field style.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct _TextFieldStyleLabel: View {
    private let label: AnyView

    nonisolated init(_ label: AnyView) {
        self.label = label
    }

    @MainActor
    public var body: some View { label }
}

@available(*, unavailable)
extension _TextFieldStyleLabel: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension TextFieldStyle where _Body == TextField<_TextFieldStyleLabel> {
    /// Shows the field unchanged.
    public func _body(configuration: TextField<_TextFieldStyleLabel>) -> TextField<_TextFieldStyleLabel> {
        configuration
    }
}

extension TextFieldStyle {
    func erasedBody(configuration: TextField<_TextFieldStyleLabel>) -> AnyView {
        AnyView(_body(configuration: configuration))
    }
}

private struct TextFieldStyleKey: EnvironmentKey {
    static var defaultValue: (any TextFieldStyle)? { nil }
}

extension EnvironmentValues {
    var textFieldStyle: (any TextFieldStyle)? {
        get { self[TextFieldStyleKey.self] }
        set { self[TextFieldStyleKey.self] = newValue }
    }
}

public struct PlainTextFieldStyle: TextFieldStyle {
    public init() {}
}

extension View {
    nonisolated public func textFieldStyle<S>(_ style: S) -> some View where S: TextFieldStyle {
        environment(\.textFieldStyle, style)
    }
}
