import OpenSwiftUICore

public protocol TextFieldStyle {}

public struct PlainTextFieldStyle: TextFieldStyle {
    public init() {}
}

/// A text field style with a rounded border.
@available(OpenSwiftUI_v1_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct RoundedBorderTextFieldStyle: TextFieldStyle {
    public init() {}
}

@available(*, unavailable)
extension RoundedBorderTextFieldStyle: Sendable {}

/// A text field style with a square border.
@available(OpenSwiftUI_v1_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
public struct SquareBorderTextFieldStyle: TextFieldStyle {
    public init() {}
}

@available(*, unavailable)
extension SquareBorderTextFieldStyle: Sendable {}

extension View {
    nonisolated public func textFieldStyle<S>(_ style: S) -> some View where S: TextFieldStyle {
        environment(\.textFieldBorder, TextFieldBorder(style))
    }
}

/// The border a text field is drawn with.
enum TextFieldBorder {
    case plain
    case rounded
    case square

    init(_ style: some TextFieldStyle) {
        self = .square
        #if os(macOS)
        if style is PlainTextFieldStyle {
            self = .plain
        } else if style is RoundedBorderTextFieldStyle {
            self = .rounded
        }
        #endif
    }
}

private struct TextFieldBorderKey: EnvironmentKey {
    static var defaultValue: TextFieldBorder { .square }
}

extension EnvironmentValues {
    var textFieldBorder: TextFieldBorder {
        get { self[TextFieldBorderKey.self] }
        set { self[TextFieldBorderKey.self] = newValue }
    }
}
