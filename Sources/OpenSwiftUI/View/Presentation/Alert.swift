// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// The title, message, and dismissal buttons of an alert.
@available(OpenSwiftUI_v1_0, *)
public struct Alert {
    let title: Text
    let message: Text?
    let buttons: [Button]

    /// A button that dismisses an alert, optionally performing an action.
    public struct Button {
        let label: Text?
        let role: ButtonRole?
        let action: (() -> Void)?

        public static func `default`(_ label: Text, action: (() -> Void)? = nil) -> Button {
            Button(label: label, role: nil, action: action)
        }

        public static func destructive(_ label: Text, action: (() -> Void)? = nil) -> Button {
            Button(label: label, role: .destructive, action: action)
        }

        public static func cancel(_ label: Text, action: (() -> Void)? = nil) -> Button {
            Button(label: label, role: .cancel, action: action)
        }

        public static func cancel(_ action: (() -> Void)? = nil) -> Button {
            Button(label: nil, role: .cancel, action: action)
        }
    }

    public init(title: Text, message: Text? = nil, dismissButton: Button? = nil) {
        self.title = title
        self.message = message
        buttons = dismissButton.map { [$0] } ?? []
    }

    public init(title: Text, message: Text? = nil, primaryButton: Button, secondaryButton: Button) {
        self.title = title
        self.message = message
        buttons = [primaryButton, secondaryButton]
    }
}
