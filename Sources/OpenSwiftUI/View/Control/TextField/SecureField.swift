// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import OpenSwiftUICore

/// A control into which people securely enter private text.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct SecureField<Label: View>: View {
    @Binding private var text: String
    @Environment(\.submitAction) private var submitAction
    private let label: Label
    private let prompt: Text?
    private let onCommit: () -> Void

    private init(text: Binding<String>, label: Label, prompt: Text?, onCommit: @escaping () -> Void) {
        _text = text
        self.label = label
        self.prompt = prompt
        self.onCommit = onCommit
    }

    /// Creates a field with a custom label and an optional placeholder prompt.
    @available(OpenSwiftUI_v3_0, *)
    public init(text: Binding<String>, prompt: Text? = nil, @ViewBuilder label: () -> Label) {
        self.init(text: text, label: label(), prompt: prompt, onCommit: {})
    }

    @MainActor
    public var body: some View {
        HStack {
            if #available(OpenSwiftUI_v6_0, *) {
                TextFieldLabel(label: label)
            } else {
                label
            }
            AppKitSecureField(
                text: $text,
                prompt: prompt,
                onCommit: onCommit,
                onSubmit: submitAction?.triggers.contains(.text) == true ? submitAction?.action : nil
            )
        }
    }
}

@available(*, unavailable)
extension SecureField: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension SecureField where Label == Text {
    /// Creates a field with a localized title and an optional placeholder prompt.
    @available(OpenSwiftUI_v3_0, *)
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?) {
        self.init(text: text, label: Text(titleKey), prompt: prompt, onCommit: {})
    }

    /// Creates a field with a localized title and an action for Return.
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, onCommit: @escaping () -> Void = {}) {
        self.init(text: text, label: Text(titleKey), prompt: nil, onCommit: onCommit)
    }
}

private struct AppKitSecureField: NSViewRepresentable {
    @Binding var text: String
    var prompt: Text?
    var onCommit: () -> Void
    var onSubmit: (() -> Void)?

    func makeNSView(context: Context) -> FocusSecureTextField {
        let view = FocusSecureTextField()
        context.coordinator.focus = view.focus
        view.connect(context.coordinator)
        view.target = context.coordinator
        view.action = #selector(Coordinator.submit(_:))
        (view.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = false
        return view
    }

    func updateNSView(_ view: FocusSecureTextField, context: Context) {
        context.coordinator.text = $text
        context.coordinator.onCommit = onCommit
        context.coordinator.onSubmit = onSubmit
        view.isEnabled = context.environment.isEnabled
        let placeholder = prompt?.resolveString(in: context.environment)
        if view.placeholderString != placeholder { view.placeholderString = placeholder }
        if view.stringValue != text { view.stringValue = text }
        view.focus.configure(
            context.environment.focusRequest,
            exitAction: context.environment.isEnabled ? context.environment.appKitExitAction : nil
        )
    }

    static func dismantleNSView(_ view: FocusSecureTextField, coordinator: Coordinator) {
        view.target = nil
        view.connect(nil)
        view.focus.configure(nil)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onCommit: onCommit, onSubmit: onSubmit)
    }

    final class FocusSecureTextField: NSSecureTextField {
        lazy var focus = AppKitFocusBinding(view: self)

        // Darling declares the delegate as a pair of methods, macOS as a property.
        func connect(_ coordinator: Coordinator?) {
            #if OPENSWIFTUI_DARLING
            setDelegate(coordinator)
            #else
            delegate = coordinator
            #endif
        }

        override func doCommand(by selector: Selector) {
            if !focus.handleExitCommand(selector) {
                super.doCommand(by: selector)
            }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            focus.scheduleUpdate()
        }

        override func becomeFirstResponder() -> Bool {
            guard super.becomeFirstResponder() else { return false }
            focus.reportFocus(true)
            return true
        }

        override func resignFirstResponder() -> Bool {
            guard super.resignFirstResponder() else { return false }
            focus.reportFocus(false)
            return true
        }
    }

    final class Coordinator: PlatformViewCoordinator {
        var text: Binding<String>
        var onCommit: () -> Void
        var onSubmit: (() -> Void)?
        weak var focus: AppKitFocusBinding?

        init(text: Binding<String>, onCommit: @escaping () -> Void, onSubmit: (() -> Void)?) {
            self.text = text
            self.onCommit = onCommit
            self.onSubmit = onSubmit
        }

        // Darling declares these notifications on NSObject, macOS in NSTextFieldDelegate.
        #if OPENSWIFTUI_DARLING
        @objc override func controlTextDidChange(_ notification: Notification) {
            didChange(notification)
        }

        @objc override func controlTextDidEndEditing(_ notification: Notification) {
            didEndEditing(notification)
        }
        #else
        @objc func controlTextDidChange(_ notification: Notification) {
            didChange(notification)
        }

        @objc func controlTextDidEndEditing(_ notification: Notification) {
            didEndEditing(notification)
        }
        #endif

        private func didChange(_ notification: Notification) {
            if let field = notification.object as? NSTextField { updateText(from: field) }
        }

        private func didEndEditing(_ notification: Notification) {
            didChange(notification)
            focus?.reportFocus(false)
        }

        @objc func submit(_ field: NSTextField) {
            updateText(from: field)
            onCommit()
            onSubmit?()
        }

        private func updateText(from field: NSTextField) {
            let newValue = field.stringValue
            if newValue != text.wrappedValue { text.wrappedValue = newValue }
        }
    }
}

#if !OPENSWIFTUI_DARLING
extension AppKitSecureField.Coordinator: NSTextFieldDelegate {}
#endif
#endif
