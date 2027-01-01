//
//  SearchFieldTypingTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc), .disabled(if: attributeGraphVendor == .oag))
struct SearchFieldTypingTests {
    /// Text whose updates can read an older value than the latest one, as state
    /// does while a write waits for its transaction.
    private final class LaggingText: Location {
        var wasRead = false
        var current = ""
        var pending: String?

        func get() -> String { current }

        func set(_ value: String, transaction: Transaction) { current = value }

        func update() -> (String, Bool) { (pending ?? current, true) }

        static func == (lhs: LaggingText, rhs: LaggingText) -> Bool { lhs === rhs }
    }

    @Test
    func refreshBetweenTwoLettersKeepsBoth() throws {
        try withFocusedSearchField { text, field, type, refresh in
            type("L")
            text.pending = "L"
            type("i")
            try refresh()
            #expect(field.stringValue == "Li")
            type("b")
            #expect(field.stringValue == "Lib")
            #expect(text.current == "Lib")
        }
    }

    // Two late refreshes, each with an older text. Writing them would empty the field
    // and fill it again, which can leave the letter selected for the next one to replace.
    @Test
    func olderTextsAfterTheFirstLetterKeepIt() throws {
        try withFocusedSearchField { text, field, type, refresh in
            type("L")
            text.pending = ""
            try refresh()
            text.pending = "L"
            try refresh()
            type("i")
            #expect(field.stringValue == "Li")
            #expect(text.current == "Li")
        }
    }

    @Test
    func textChangedByTheAppReplacesTheTypedText() throws {
        try withFocusedSearchField { text, field, type, refresh in
            type("serif")
            text.pending = "serif"
            text.current = "sans serif"
            try refresh()
            #expect(field.stringValue == "sans serif")
            type("s")
            #expect(text.current == "sans serifs")
        }
    }

    @Test
    func composedTextIsNotReplaced() throws {
        try withFocusedSearchField { text, field, _, refresh in
            let editor = try #require(field.currentEditor() as? NSTextView)
            editor.setMarkedText(
                "ni",
                selectedRange: NSRange(location: 2, length: 0),
                replacementRange: NSRange(location: 0, length: 0)
            )
            text.current = "other"
            try refresh()
            #expect(editor.hasMarkedText())
            #expect(field.stringValue == "ni")
        }
    }

    // The toolbar takes the field's editor away while it moves the field.
    @Test
    func anOlderTextDuringAToolbarMoveKeepsTheTypedLetters() throws {
        try withFocusedSearchField { text, field, type, refresh in
            type("L")
            type("i")
            let restore = try #require(field as? ToolbarFocusKeeping).keepFocusThroughNewToolbar()
            field.window?.makeFirstResponder(nil)
            text.pending = "L"
            try refresh()
            restore()
            #expect(field.stringValue == "Li")
            type("b")
            #expect(text.current == "Lib")
        }
    }

    private func withFocusedSearchField(
        _ body: (LaggingText, NSSearchField, (String) -> Void, () throws -> Void) throws -> Void
    ) throws {
        let text = LaggingText()
        let binding = Binding(value: "", location: LocationBox(text))
        func makeView() throws -> AnyView {
            let host = NSHostingView(rootView: Color.red.searchable(text: binding, prompt: "Find"))
            let items = Update.ensure {
                host.viewGraph.addPreference(ToolbarPreferenceKey.self)
                host.updateGraph()
                return host.viewGraph.preferenceValues()[ToolbarPreferenceKey.self].value
            }
            return AnyView(try #require(items.first).element.view)
        }
        func wait() {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let itemHost = NSHostingView(rootView: try makeView())
        window.contentView = itemHost
        defer { window.contentView = nil }
        itemHost.layoutSubtreeIfNeeded()
        func searchField(in view: NSView) -> NSSearchField? {
            (view as? NSSearchField) ?? view.subviews.lazy.compactMap { searchField(in: $0) }.first
        }
        let field = try #require(searchField(in: itemHost))
        window.makeFirstResponder(field)
        wait()

        try body(text, field, { letters in
            (field.currentEditor() as? NSTextView)?.insertText(
                letters, replacementRange: NSRange(location: NSNotFound, length: 0)
            )
        }, {
            itemHost.rootView = try makeView()
            itemHost.layoutSubtreeIfNeeded()
            wait()
        })
    }
}
#endif
