//
//  Button.swift
//  OpenSwiftUI
//
//  Audited for 3.5.2
//  Status: WIP

public struct Button<Label>: View where Label: View {
    private let role: ButtonRole?
    private let action: () -> Void
    private let label: Label
    @Environment(\.buttonStyles) private var styles
    @Environment(\.isEnabled) private var isEnabled
    #if os(macOS)
    @Environment(\.collectsAlertActions) private var collectsAlertActions
    @Environment(\.collectsMenuItems) private var collectsMenuItems
    #endif

    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.role = nil
        self.action = action
        self.label = label()
    }

    /// Creates a button with a semantic role and a custom label.
    @available(OpenSwiftUI_v3_0, *)
    public init(role: ButtonRole?, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.role = role
        self.action = action
        self.label = label()
    }

    public var body: some View {
        #if os(macOS)
        if #available(OpenSwiftUI_v3_0, *), collectsAlertActions {
            AlertActionPreference(label: label, role: role, action: action)
        } else if collectsMenuItems {
            Color.clear.modifier(MenuButtonModifier(label: label, action: action))
        } else {
            styledLabel.keyboardShortcutBindingBehavior(action: trigger) { label }
        }
        #else
        styledLabel
        #endif
    }

    @ViewBuilder private var styledLabel: some View {
        if let style = styles.last {
            styled(style)
        } else if role == .destructive {
            label.foregroundColor(.red).onTapGesture(perform: trigger)
        } else {
            label.onTapGesture(perform: trigger)
        }
    }

    private func trigger() {
        if isEnabled {
            action()
        }
    }

    private func styled<S: PrimitiveButtonStyle>(_ style: S) -> AnyView {
        AnyView(
            ResolvedButtonStyle(configuration: PrimitiveButtonStyleConfiguration(role: role, action: trigger))
                .modifier(PrimitiveButtonStyleModifier(style: style))
                .viewAlias(PrimitiveButtonStyleConfiguration.Label.self) { label }
                // A button that the style itself makes gets the next style.
                .transformEnvironment(\.buttonStyles) { _ = $0.popLast() }
        )
    }
}

extension Button where Label == PrimitiveButtonStyleConfiguration.Label {
    /// Creates the button that a style was asked to draw.
    public init(_ configuration: PrimitiveButtonStyleConfiguration) {
        self.role = configuration.role
        self.action = configuration.trigger
        self.label = configuration.label
    }
}

extension Button where Label == Text {
    /// Creates a button with a localized text label.
    public init(_ titleKey: LocalizedStringKey, action: @escaping () -> Void) {
        self.init(action: action) { Text(titleKey) }
    }

    /// Creates a button with a text label from a string value.
    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, action: @escaping () -> Void) {
        self.init(action: action) { Text(title) }
    }

    /// Creates a button with a localized label and a semantic role.
    @available(OpenSwiftUI_v3_0, *)
    public init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping () -> Void) {
        self.init(role: role, action: action) { Text(titleKey) }
    }

    /// Creates a button with a string label and a semantic role.
    @available(OpenSwiftUI_v3_0, *)
    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, role: ButtonRole?, action: @escaping () -> Void) {
        self.init(role: role, action: action) { Text(title) }
    }
}
