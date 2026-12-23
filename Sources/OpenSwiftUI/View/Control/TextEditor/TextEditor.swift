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
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.allowsUndo = true
        textView.setDelegate(context.coordinator)
        if textView.string != text { textView.string = text }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.text = $text
        guard let textView = scrollView.documentView as? NSTextView else { return }
        textView.isEditable = context.environment.isEnabled
        if textView.string != text { textView.string = text }
    }

    func _overrideSizeThatFits(_ size: inout CGSize, in proposal: _ProposedSize, nsView: NSScrollView) {
        if let width = proposal.width, width.isFinite, width > 0 { size.width = width }
        if let height = proposal.height, height.isFinite, height > 0 { size.height = height }
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        (scrollView.documentView as? NSTextView)?.setDelegate(nil)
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
        // methods on NSObject, so this change notification is an override.
        override func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            if textView.string != text.wrappedValue { text.wrappedValue = textView.string }
        }
    }
}
#endif
