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
    @Environment(\.borderedButtonProminence) private var borderedProminence
    @Environment(\.usesLinkButtonStyle) private var usesLinkStyle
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
            styledLabel
        }
        #else
        styledLabel
        #endif
    }

    @ViewBuilder private var styledLabel: some View {
        if usesLinkStyle {
            LinkButtonSurface(label: label, action: action)
        } else if #available(OpenSwiftUI_v3_0, *), let borderedProminence {
            BorderedButtonSurface(label: label, role: role, action: action, prominent: borderedProminence)
        } else if role == .destructive {
            label.foregroundColor(.red).onTapGesture(perform: action)
        } else {
            label.onTapGesture(perform: action)
        }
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
