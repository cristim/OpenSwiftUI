// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

// MARK: - Styles in the environment

private struct ButtonStylesKey: EnvironmentKey {
    static var defaultValue: [any PrimitiveButtonStyle] { [] }
}

extension EnvironmentValues {
    /// The styles for buttons, the innermost last. They are in the environment because it also reaches the content
    /// of scroll views and lists, which have a view graph of their own.
    var buttonStyles: [any PrimitiveButtonStyle] {
        get { self[ButtonStylesKey.self] }
        set { self[ButtonStylesKey.self] = newValue }
    }
}

// MARK: - PrimitiveButtonStyle

struct PrimitiveButtonStyleModifier<Style: PrimitiveButtonStyle>: StyleModifier {
    var style: Style

    init(style: Style) {
        self.style = style
    }

    func styleBody(configuration: PrimitiveButtonStyleConfiguration) -> Style.Body {
        style.makeBody(configuration: configuration)
    }
}

struct ResolvedButtonStyle: StyleableView {
    var configuration: PrimitiveButtonStyleConfiguration

    static var defaultStyleModifier: PrimitiveButtonStyleModifier<PlainButtonStyle> {
        PrimitiveButtonStyleModifier(style: PlainButtonStyle())
    }
}

// MARK: - ButtonStyle

/// Gives a `ButtonStyle` the interaction it leaves to the system.
struct PressableButtonStyle<Style: ButtonStyle>: PrimitiveButtonStyle {
    var style: Style

    func makeBody(configuration: Configuration) -> some View {
        PressableButton(style: style, configuration: configuration)
    }
}

private struct PressableButton<Style: ButtonStyle>: View {
    var style: Style
    var configuration: PrimitiveButtonStyleConfiguration
    @State private var isPressed = false

    var body: some View {
        ResolvedPressableButtonStyle(
            configuration: ButtonStyleConfiguration(isPressed: isPressed, role: configuration.role)
        )
        .modifier(ButtonStyleModifier(style: style))
        .viewAlias(ButtonStyleConfiguration.Label.self) { configuration.label }
        ._onButtonGesture(pressing: { isPressed = $0 }, perform: configuration.trigger)
    }
}

private struct ButtonStyleModifier<Style: ButtonStyle>: StyleModifier {
    var style: Style

    init(style: Style) {
        self.style = style
    }

    func styleBody(configuration: ButtonStyleConfiguration) -> Style.Body {
        style.makeBody(configuration: configuration)
    }
}

private struct ResolvedPressableButtonStyle: StyleableView {
    var configuration: ButtonStyleConfiguration

    static var defaultStyleModifier: ButtonStyleModifier<LabelOnlyButtonStyle> {
        ButtonStyleModifier(style: LabelOnlyButtonStyle())
    }
}

private struct LabelOnlyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}
