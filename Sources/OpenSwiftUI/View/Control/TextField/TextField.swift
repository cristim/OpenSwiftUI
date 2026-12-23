// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
#endif
public import OpenSwiftUICore

public nonisolated struct TextField<Label: View>: View {
    @Binding private var text: String
    @Environment(\.submitAction) private var submitAction
    @Environment(\.textFieldStyle) private var style
    /// Set on the field handed to a style, which must not be styled again.
    private var isStyleConfiguration = false
    private let label: Label
    private let prompt: Text?
    private let axis: Axis
    private let onEditingChanged: (Bool) -> Void
    private let onCommit: () -> Void

    private init(
        text: Binding<String>,
        label: Label,
        prompt: Text? = nil,
        axis: Axis = .horizontal,
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        onCommit: @escaping () -> Void = {}
    ) {
        _text = text
        self.label = label
        self.prompt = prompt
        self.axis = axis
        self.onEditingChanged = onEditingChanged
        self.onCommit = onCommit
    }

    /// Creates a field with a custom label and an optional placeholder prompt.
    @available(OpenSwiftUI_v3_0, *)
    public init(text: Binding<String>, prompt: Text? = nil, @ViewBuilder label: () -> Label) {
        self.init(text: text, label: label(), prompt: prompt)
    }

    @MainActor
    public var body: some View {
        if let style, !isStyleConfiguration {
            style.erasedBody(configuration: styleConfiguration())
        } else {
            field
        }
    }

    @MainActor
    private func styleConfiguration() -> TextField<_TextFieldStyleLabel> {
        var configuration = TextField<_TextFieldStyleLabel>(
            text: $text,
            label: _TextFieldStyleLabel(AnyView(label)),
            prompt: prompt,
            axis: axis,
            onEditingChanged: onEditingChanged,
            onCommit: onCommit
        )
        configuration.isStyleConfiguration = true
        return configuration
    }

    @MainActor
    @ViewBuilder
    private var field: some View {
        #if os(macOS)
        HStack {
            if #available(OpenSwiftUI_v6_0, *) {
                TextFieldLabel(label: label)
            } else {
                label
            }
            AppKitTextField(
                text: $text,
                prompt: prompt,
                axis: axis,
                onEditingChanged: onEditingChanged,
                onCommit: onCommit,
                onSubmit: submitAction?.triggers.contains(.text) == true ? submitAction?.action : nil
            )
        }
        #else
        label
        #endif
    }
}

extension TextField where Label == Text {
    public init(
        _ titleKey: LocalizedStringKey,
        text: Binding<String>,
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        onCommit: @escaping () -> Void = {}
    ) {
        self.init(text: text, label: Text(titleKey), onEditingChanged: onEditingChanged, onCommit: onCommit)
    }

    /// Creates a field with a localized title and an optional placeholder prompt.
    @available(OpenSwiftUI_v3_0, *)
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?) {
        self.init(text: text, label: Text(titleKey), prompt: prompt)
    }

    /// Creates a field with a string title and a preferred axis for overflowing text.
    @available(OpenSwiftUI_v4_0, *)
    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, axis: Axis) {
        self.init(text: text, label: Text(verbatim: String(title)), axis: axis)
    }

    /// Creates a field with a string title and editing and submission callbacks.
    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S,
        text: Binding<String>,
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        onCommit: @escaping () -> Void = {}
    ) {
        self.init(text: text, label: Text(verbatim: String(title)), onEditingChanged: onEditingChanged, onCommit: onCommit)
    }
}

#if os(macOS)
@available(OpenSwiftUI_v6_0, *)
nonisolated struct TextFieldLabel<Label: View>: View {
    let label: Label
    @Environment(\.labelsVisibility) private var visibility

    @MainActor
    var body: some View {
        if visibility != .hidden { label }
    }
}

private struct AppKitTextField: NSViewRepresentable {
    @Binding var text: String
    var prompt: Text?
    var axis: Axis
    var onEditingChanged: (Bool) -> Void
    var onCommit: () -> Void
    var onSubmit: (() -> Void)?

    func makeNSView(context: Context) -> FocusTextField {
        let view = FocusTextField()
        context.coordinator.focus = view.focus
        view.connect(context.coordinator)
        view.target = context.coordinator
        view.action = #selector(Coordinator.submit(_:))
        (view.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = false
        return view
    }

    func updateNSView(_ view: FocusTextField, context: Context) {
        context.coordinator.text = $text
        context.coordinator.onEditingChanged = onEditingChanged
        context.coordinator.onCommit = onCommit
        context.coordinator.onSubmit = onSubmit
        view.configure(axis: axis)
        view.isEnabled = context.environment.isEnabled
        let placeholder = prompt?.resolveString(in: context.environment)
        if view.placeholderString != placeholder { view.placeholderString = placeholder }
        if view.stringValue != text { view.stringValue = text }
        view.focus.configure(
            context.environment.focusRequest,
            exitAction: context.environment.isEnabled ? context.environment.appKitExitAction : nil
        )
    }

    func _overrideSizeThatFits(_ size: inout CGSize, in proposal: _ProposedSize, nsView: FocusTextField) {
        guard axis == .vertical, let width = proposal.width, width.isFinite, width > 0,
              let cell = nsView.cell as? NSTextFieldCell else { return }
        let availableHeight = CGFloat.greatestFiniteMagnitude
        let measured = cell.cellSize(forBounds: CGRect(x: 0, y: 0, width: width, height: availableHeight))
        size = CGSize(width: width, height: max(measured.height, nsView.intrinsicContentSize.height))
    }

    static func dismantleNSView(_ view: FocusTextField, coordinator: Coordinator) {
        view.target = nil
        view.connect(nil)
        view.focus.configure(nil)
        if let end = coordinator.endEditing() { Update.enqueueAction(end) }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onEditingChanged: onEditingChanged, onCommit: onCommit, onSubmit: onSubmit)
    }

    final class FocusTextField: NSTextField {
        lazy var focus = AppKitFocusBinding(view: self)
        private var configuredAxis: Axis?

        // Darling declares the delegate as a pair of methods, macOS as a property.
        func connect(_ coordinator: Coordinator?) {
            #if OPENSWIFTUI_DARLING
            setDelegate(coordinator)
            #else
            delegate = coordinator
            #endif
        }

        func configure(axis: Axis) {
            guard configuredAxis != axis, let cell = cell as? NSTextFieldCell else { return }
            configuredAxis = axis
            let wraps = axis == .vertical
            cell.usesSingleLineMode = !wraps
            cell.isScrollable = !wraps
            cell.wraps = wraps
            maximumNumberOfLines = wraps ? 0 : 1
            if let editor = currentEditor() as? NSTextView {
                editor.isHorizontallyResizable = !wraps
                let textContainer: NSTextContainer? = editor.textContainer
                textContainer?.widthTracksTextView = wraps
            }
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
        var onEditingChanged: (Bool) -> Void
        var onCommit: () -> Void
        var onSubmit: (() -> Void)?
        weak var focus: AppKitFocusBinding?
        private var isEditing = false

        init(
            text: Binding<String>,
            onEditingChanged: @escaping (Bool) -> Void,
            onCommit: @escaping () -> Void,
            onSubmit: (() -> Void)?
        ) {
            self.text = text
            self.onEditingChanged = onEditingChanged
            self.onCommit = onCommit
            self.onSubmit = onSubmit
        }

        // Darling declares these notifications on NSObject, macOS in NSTextFieldDelegate.
        #if OPENSWIFTUI_DARLING
        @objc override func controlTextDidBeginEditing(_ notification: Notification) {
            didBeginEditing()
        }

        @objc override func controlTextDidChange(_ notification: Notification) {
            didChange(notification)
        }

        @objc override func controlTextDidEndEditing(_ notification: Notification) {
            didEndEditing(notification)
        }
        #else
        @objc func controlTextDidBeginEditing(_ notification: Notification) {
            didBeginEditing()
        }

        @objc func controlTextDidChange(_ notification: Notification) {
            didChange(notification)
        }

        @objc func controlTextDidEndEditing(_ notification: Notification) {
            didEndEditing(notification)
        }
        #endif

        private func didBeginEditing() {
            guard !isEditing else { return }
            isEditing = true
            onEditingChanged(true)
        }

        private func didChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            updateText(from: field)
            if let field = field as? FocusTextField, (field.cell as? NSTextFieldCell)?.wraps == true {
                field.invalidateIntrinsicContentSize()
            }
        }

        private func didEndEditing(_ notification: Notification) {
            if let field = notification.object as? NSTextField { updateText(from: field) }
            focus?.reportFocus(false)
            endEditing()?()
        }

        // The text field sends its ordinary control action for Return.
        @objc func submit(_ field: NSTextField) {
            updateText(from: field)
            onCommit()
            onSubmit?()
        }

        func endEditing() -> (() -> Void)? {
            guard isEditing else { return nil }
            isEditing = false
            let callback = onEditingChanged
            return { callback(false) }
        }

        private func updateText(from field: NSTextField) {
            let newValue = field.stringValue
            if newValue != text.wrappedValue { text.wrappedValue = newValue }
        }
    }
}

#if !OPENSWIFTUI_DARLING
extension AppKitTextField.Coordinator: NSTextFieldDelegate {}
#endif
#endif
