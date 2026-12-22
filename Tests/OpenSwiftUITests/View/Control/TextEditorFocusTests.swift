//
//  TextEditorFocusTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import Testing

@MainActor
private final class FocusRecord {
    var focused = false
    var setFocused: (Bool) -> Void = { _ in }
    var setDisabled: (Bool) -> Void = { _ in }
    var remove: () -> Void = {}
}

private struct FocusEditor: View {
    let record: FocusRecord
    @State private var text = "text"
    @State private var other = ""
    @State private var disabled = false
    @State private var shown = true
    @FocusState private var focused: Bool

    var body: some View {
        let _ = (record.focused = focused)
        VStack {
            if shown {
                TextEditor(text: $text).focused($focused).disabled(disabled)
            }
            TextField("Other", text: $other)
        }
        .onAppear {
            record.setFocused = { focused = $0 }
            record.setDisabled = { disabled = $0 }
            record.remove = { shown = false }
        }
    }
}

@MainActor
@Suite(.serialized)
struct TextEditorFocusTests {
    // Focus is reported, and the graph updated, on later turns of the main queue.
    private func settle(_ host: NSView) async throws {
        for _ in 0 ..< 5 {
            try await Task.sleep(nanoseconds: 50_000_000)
            host.needsLayout = true
            host.layoutSubtreeIfNeeded()
        }
    }

    private func views<T: NSView>(_ type: T.Type, in view: NSView) -> [T] {
        ((view as? T).map { [$0] } ?? []) + view.subviews.flatMap { views(type, in: $0) }
    }

    private func withEditor(
        check: (NSWindow, FocusRecord, NSTextView, () async throws -> Void) async throws -> Void
    ) async throws {
        let record = FocusRecord()
        let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: FocusEditor(record: record))
        host.frame = frame
        window.contentView = host
        defer { window.close() }
        try await settle(host)
        // The field editor of a focused field is a text view too.
        let editor = try #require(views(NSTextView.self, in: host).first { !$0.isFieldEditor })
        window.makeFirstResponder(nil)
        try await settle(host)
        try await check(window, record, editor) { try await settle(host) }
    }

    // Mutation: do not configure the focus binding in `updateNSView`.
    @Test
    func bindingFocusesAndResignsTheEditor() async throws {
        try await withEditor { window, record, editor, settle in
            record.setFocused(true)
            try await settle()
            #expect(window.firstResponder === editor)
            record.setFocused(false)
            try await settle()
            #expect(window.firstResponder !== editor)
        }
    }

    // Mutations: do not report in `becomeFirstResponder`, or in `resignFirstResponder`.
    @Test
    func movingTheFirstResponderUpdatesTheBinding() async throws {
        try await withEditor { window, record, editor, settle in
            #expect(window.makeFirstResponder(editor))
            try await settle()
            #expect(record.focused)
            let field = try #require(window.contentView.flatMap { views(NSTextField.self, in: $0).first })
            #expect(window.makeFirstResponder(field))
            try await settle()
            #expect(!record.focused)
        }
    }

    // Mutations: drop `relinquish`; accept first responder while not editable.
    @Test
    func disabledEditorGivesUpAndRefusesFocus() async throws {
        try await withEditor { window, record, editor, settle in
            record.setFocused(true)
            try await settle()
            record.setDisabled(true)
            try await settle()
            #expect(window.firstResponder !== editor)
            #expect(!record.focused)
            record.setFocused(true)
            try await settle()
            #expect(window.firstResponder !== editor)
        }
    }

    // Mutation: do not clear the binding in `dismantleNSView`.
    @Test
    func removingTheFocusedEditorClearsTheBinding() async throws {
        try await withEditor { _, record, _, settle in
            record.setFocused(true)
            try await settle()
            try #require(record.focused)
            record.remove()
            try await settle()
            #expect(!record.focused)
        }
    }
}
#endif
