// Copyright (C) 2026 Darling contributors
//
// TextEditor, the multi-line plain text editor.

#if os(macOS)
import AppKit
#endif
public import OpenSwiftUICore

/// A view that displays an editable, multi-line plain text field.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct TextEditor: View {
    @Binding private var text: String

    /// Creates a text editor that edits a string binding.
    public init(text: Binding<String>) {
        _text = text
    }

    @MainActor
    public var body: some View {
        #if os(macOS)
        AppKitTextEditor(text: $text)
        #else
        Text(verbatim: text)
        #endif
    }
}

#if os(macOS)
@available(OpenSwiftUI_v1_0, *)
private struct AppKitTextEditor: NSViewRepresentable {
    @Binding var text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.autohidesScrollers = true
        guard let textView = Self.textView(in: scrollView) else { return scrollView }
        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.allowsUndo = true
        Self.connect(textView, to: context.coordinator)
        if textView.string != text { textView.string = text }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.text = $text
        guard let textView = Self.textView(in: scrollView) else { return }
        textView.isEditable = context.environment.isEnabled
        if textView.string != text { textView.string = text }
    }

    func _overrideSizeThatFits(_ size: inout CGSize, in proposal: _ProposedSize, nsView: NSScrollView) {
        if let width = proposal.width, width.isFinite, width > 0 { size.width = width }
        if let height = proposal.height, height.isFinite, height > 0 { size.height = height }
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        guard let textView = textView(in: scrollView) else { return }
        connect(textView, to: nil)
    }

    // Darling declares the document view as a method, macOS as a property.
    private static func textView(in scrollView: NSScrollView) -> NSTextView? {
        #if OPENSWIFTUI_DARLING
        scrollView.documentView() as? NSTextView
        #else
        scrollView.documentView as? NSTextView
        #endif
    }

    // Darling declares the delegate as a pair of methods, macOS as a property.
    private static func connect(_ textView: NSTextView, to coordinator: Coordinator?) {
        #if OPENSWIFTUI_DARLING
        textView.setDelegate(coordinator)
        #else
        textView.delegate = coordinator
        #endif
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        // The Darling SDK imports AppKit's informal delegate categories as
        // methods on NSObject, so this change notification is an override there.
        #if OPENSWIFTUI_DARLING
        override func textDidChange(_ notification: Notification) {
            didChange(notification)
        }
        #else
        @objc func textDidChange(_ notification: Notification) {
            didChange(notification)
        }
        #endif

        private func didChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            if textView.string != text.wrappedValue { text.wrappedValue = textView.string }
        }
    }
}

#if !OPENSWIFTUI_DARLING
extension AppKitTextEditor.Coordinator: NSTextViewDelegate {}
#endif
#endif
