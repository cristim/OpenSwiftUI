//
//  TextEditorTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import Testing

@MainActor
private final class Record {
    var text = "first"
    var setText: (String) -> Void = { _ in }
    var setDisabled: (Bool) -> Void = { _ in }
}

private struct Editor: View {
    let record: Record
    @State private var text = "first"
    @State private var disabled = false

    var body: some View {
        let _ = (record.text = text)
        TextEditor(text: $text)
            .disabled(disabled)
            .onAppear {
                record.setText = { text = $0 }
                record.setDisabled = { disabled = $0 }
            }
    }
}

@MainActor
@Suite(.serialized)
struct TextEditorTests {
    // State changes reach the views on later turns of the main queue.
    private func settle(_ host: NSView) async throws {
        for _ in 0 ..< 5 {
            try await Task.sleep(nanoseconds: 50_000_000)
            host.needsLayout = true
            host.layoutSubtreeIfNeeded()
        }
    }

    private func textView(in view: NSView) -> NSTextView? {
        (view as? NSTextView) ?? view.subviews.lazy.compactMap { textView(in: $0) }.first
    }

    // Mutation: return nil from `AppKitTextEditor.textView(in:)`.
    @Test
    func editorShowsAndEditsTheBinding() async throws {
        let record = Record()
        let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Editor(record: record))
        host.frame = frame
        window.contentView = host
        defer { window.close() }
        try await settle(host)

        let editor = try #require(textView(in: host))
        #expect(editor.string == "first")

        record.setText("second")
        try await settle(host)
        #expect(editor.string == "second")

        editor.string = "typed"
        editor.didChangeText()
        try await settle(host)
        #expect(record.text == "typed")

        record.setDisabled(true)
        try await settle(host)
        #expect(!editor.isEditable)
    }
}
#endif
