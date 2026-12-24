// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
#endif
public import Foundation
@_spi(ForOpenSwiftUIOnly) public import OpenSwiftUICore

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
    /// Set for a formatted field: whether a draft parses. Such a field writes only on Return and at the end of editing.
    private let parses: ((String) -> Bool)?

    private init(
        text: Binding<String>,
        label: Label,
        prompt: Text? = nil,
        axis: Axis = .horizontal,
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        onCommit: @escaping () -> Void = {},
        parses: ((String) -> Bool)? = nil
    ) {
        _text = text
        self.label = label
        self.prompt = prompt
        self.axis = axis
        self.onEditingChanged = onEditingChanged
        self.onCommit = onCommit
        self.parses = parses
    }

    private init<V>(
        formatted value: Binding<V>,
        formatter: Formatter,
        label: Label,
        prompt: Text? = nil,
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        onCommit: @escaping () -> Void = {}
    ) {
        let projection = FormatterText<V>(formatter: formatter)
        self.init(
            text: value.projecting(projection),
            label: label,
            prompt: prompt,
            onEditingChanged: onEditingChanged,
            onCommit: onCommit,
            parses: { projection.parse($0) != nil }
        )
    }

    /// Creates a field with a custom label and an optional placeholder prompt.
    @available(OpenSwiftUI_v3_0, *)
    public init(text: Binding<String>, prompt: Text? = nil, @ViewBuilder label: () -> Label) {
        self.init(text: text, label: label(), prompt: prompt)
    }

    /// Creates a field with a custom label that shows a value through a formatter.
    ///
    /// The value is written on Return and when editing ends, and only if the changed text parses to a `V`.
    @available(OpenSwiftUI_v3_0, *)
    public init<V>(value: Binding<V>, formatter: Formatter, prompt: Text? = nil, @ViewBuilder label: () -> Label) {
        self.init(formatted: value, formatter: formatter, label: label(), prompt: prompt)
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
            onCommit: onCommit,
            parses: parses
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
                parses: parses,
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

    /// Creates a field with a string title and an optional placeholder prompt.
    @available(OpenSwiftUI_v3_0, *)
    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, prompt: Text?) {
        self.init(text: text, label: Text(verbatim: String(title)), prompt: prompt)
    }

    /// Creates a field that shows a value as formatted text and writes what parses back to it.
    ///
    /// The value is written on Return and when editing ends, and only if the text was changed.
    @available(macOS 12.0, iOS 15.0, tvOS 15.0, watchOS 8.0, *)
    nonisolated public init<F>(
        _ titleKey: LocalizedStringKey,
        value: Binding<F.FormatInput>,
        format: F,
        prompt: Text? = nil
    ) where F: ParseableFormatStyle, F.FormatOutput == String {
        let strategy = format.parseStrategy
        self.init(
            text: value.projecting(FormattedText(format: format)),
            label: Text(titleKey),
            prompt: prompt,
            parses: { (try? strategy.parse($0)) != nil }
        )
    }

    /// Creates a field with a localized title and a prompt that shows a value through a formatter.
    @available(OpenSwiftUI_v3_0, *)
    public init<V>(_ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter, prompt: Text?) {
        self.init(formatted: value, formatter: formatter, label: Text(titleKey), prompt: prompt)
    }

    /// Creates a field with a string title and a prompt that shows a value through a formatter.
    @available(OpenSwiftUI_v3_0, *)
    @_disfavoredOverload
    public init<S: StringProtocol, V>(_ title: S, value: Binding<V>, formatter: Formatter, prompt: Text?) {
        self.init(formatted: value, formatter: formatter, label: Text(verbatim: String(title)), prompt: prompt)
    }

    /// Creates a field with a localized title, a formatted value and editing and submission callbacks.
    public init<V>(
        _ titleKey: LocalizedStringKey,
        value: Binding<V>,
        formatter: Formatter,
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        onCommit: @escaping () -> Void = {}
    ) {
        self.init(
            formatted: value,
            formatter: formatter,
            label: Text(titleKey),
            onEditingChanged: onEditingChanged,
            onCommit: onCommit
        )
    }

    /// Creates a field with a string title, a formatted value and editing and submission callbacks.
    @_disfavoredOverload
    public init<S: StringProtocol, V>(
        _ title: S,
        value: Binding<V>,
        formatter: Formatter,
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        onCommit: @escaping () -> Void = {}
    ) {
        self.init(
            formatted: value,
            formatter: formatter,
            label: Text(verbatim: String(title)),
            onEditingChanged: onEditingChanged,
            onCommit: onCommit
        )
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

// A projection and not a captured binding, which reads a stale value while views update.
@available(macOS 12.0, iOS 15.0, tvOS 15.0, watchOS 8.0, *)
private struct FormattedText<F: ParseableFormatStyle>: Projection where F.FormatOutput == String {
    let format: F

    func get(base: F.FormatInput) -> String {
        format.format(base)
    }

    func set(base: inout F.FormatInput, newValue: String) {
        if let value = try? format.parseStrategy.parse(newValue) { base = value }
    }
}

private struct FormatterText<V>: Projection {
    let formatter: Formatter

    func get(base: V) -> String {
        formatter.string(for: base) ?? ""
    }

    func set(base: inout V, newValue: String) {
        if let value = parse(newValue) { base = value }
    }

    /// Nil for a text the formatter rejects or reads as something other than a `V`.
    func parse(_ text: String) -> V? {
        var object: AnyObject?
        guard formatter.getObjectValue(&object, for: text, errorDescription: nil) else { return nil }
        return object as? V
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
    var parses: ((String) -> Bool)?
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
        context.coordinator.parses = parses
        view.configure(axis: axis)
        view.configure(border: context.environment.textFieldBorder)
        view.isEnabled = context.environment.isEnabled
        let placeholder = prompt?.resolveString(in: context.environment)
        if view.placeholderString != placeholder { view.placeholderString = placeholder }
        context.coordinator.show(text, in: view)
        view.focus.configure(
            context.environment.observedFocusRequest,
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
        let commit = coordinator.write(ofDraft: view.stringValue)
        view.target = nil
        view.connect(nil)
        view.focus.configure(nil)
        if let commit { Update.enqueueAction(commit) }
        if let end = coordinator.endEditing() { Update.enqueueAction(end) }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onEditingChanged: onEditingChanged, onCommit: onCommit, onSubmit: onSubmit)
    }

    final class FocusTextField: NSTextField {
        lazy var focus = AppKitFocusBinding(view: self)
        private var configuredAxis: Axis?
        private var configuredBorder = TextFieldBorder.square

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

        // A new field has the square bezel, so nothing is touched without a style.
        func configure(border: TextFieldBorder) {
            guard configuredBorder != border else { return }
            configuredBorder = border
            isBezeled = border != .plain
            drawsBackground = border != .plain
            bezelStyle = border == .rounded ? .roundedBezel : .squareBezel
            invalidateIntrinsicContentSize()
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
        var parses: ((String) -> Bool)?
        weak var focus: AppKitFocusBinding?
        private var isEditing = false
        /// The text last given to a formatted field; a different one is the user's draft.
        private var baseline = ""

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

        func show(_ value: String, in field: NSTextField) {
            if parses != nil {
                // A draft the user has changed stays until it is committed.
                guard field.stringValue == baseline else { return }
                baseline = value
            }
            if field.stringValue != value { field.stringValue = value }
        }

        /// The write that a changed and parsable draft of a formatted field asks for.
        func write(ofDraft draft: String) -> (() -> Void)? {
            // An unchanged text is never parsed back: formatting may have lost precision.
            guard let parses, draft != baseline, parses(draft) else { return nil }
            let text = text
            return { text.wrappedValue = draft }
        }

        /// Writes the draft of a formatted field, then shows the value's text again.
        private func commit(_ field: NSTextField) {
            write(ofDraft: field.stringValue)?()
            baseline = text.wrappedValue
            if field.stringValue != baseline { field.stringValue = baseline }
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
            if parses == nil { updateText(from: field) }
            if let field = field as? FocusTextField, (field.cell as? NSTextFieldCell)?.wraps == true {
                field.invalidateIntrinsicContentSize()
            }
        }

        private func didEndEditing(_ notification: Notification) {
            if let field = notification.object as? NSTextField { finish(field) }
            focus?.reportFocus(false)
            endEditing()?()
        }

        // The text field sends its ordinary control action for Return.
        @objc func submit(_ field: NSTextField) {
            finish(field)
            onCommit()
            onSubmit?()
        }

        func endEditing() -> (() -> Void)? {
            guard isEditing else { return nil }
            isEditing = false
            let callback = onEditingChanged
            return { callback(false) }
        }

        private func finish(_ field: NSTextField) {
            if parses == nil {
                updateText(from: field)
            } else {
                commit(field)
            }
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
