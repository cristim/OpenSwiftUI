//
//  SearchFieldStateTests.swift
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
struct SearchFieldStateTests {
    private final class Search {
        var text = ""
        var isSearching = false
        var isFocused = false
        var dismiss: DismissSearchAction?
        var setFocused: ((Bool) -> Void)?
    }

    private struct Reader: View {
        let search: Search
        @Environment(\.isSearching) private var isSearching
        @Environment(\.dismissSearch) private var dismissSearch

        var body: some View {
            search.isSearching = isSearching
            search.dismiss = dismissSearch
            return Color.clear
        }
    }

    private struct Root: View {
        let search: Search
        @FocusState private var isFocused: Bool

        var body: some View {
            search.isFocused = isFocused
            search.setFocused = { isFocused = $0 }
            return Reader(search: search)
                .searchable(text: Binding(get: { search.text }, set: { search.text = $0 }))
                .searchFocused($isFocused)
        }
    }

    private final class Requests {
        var nested: FocusRequest?
        var outer: FocusRequest?
    }

    private struct RequestReader: ViewModifier {
        let read: (FocusRequest?) -> Void
        @Environment(\.searchFocusRequest) private var focusRequest

        func body(content: Content) -> some View {
            read(focusRequest)
            return content
        }
    }

    private struct Nested: View {
        let requests: Requests
        @FocusState private var isFocused: Bool

        var body: some View {
            Color.clear
                .searchable(text: .constant(""))
                .modifier(RequestReader { requests.nested = $0 })
                .searchable(text: .constant(""))
                .modifier(RequestReader { requests.outer = $0 })
                .searchFocused($isFocused)
        }
    }

    @Test
    func searchFocusedBindsOnlyTheNearestSearchableView() {
        let requests = Requests()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let host = NSHostingView(rootView: Nested(requests: requests))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        defer { window.contentView = nil }
        #expect(requests.outer != nil)
        #expect(requests.nested == nil)
    }

    /// The searchable view and its field, each in a window: `refresh` hands the field the latest toolbar item.
    private func withSearchField(
        _ body: (Search, NSSearchField, NSWindow, () throws -> Void) throws -> Void
    ) throws {
        func makeWindow(_ view: NSView) -> NSWindow {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.contentView = view
            view.layoutSubtreeIfNeeded()
            return window
        }
        func searchField(in view: NSView) -> NSSearchField? {
            (view as? NSSearchField) ?? view.subviews.lazy.compactMap { searchField(in: $0) }.first
        }

        let search = Search()
        let host = NSHostingView(rootView: Root(search: search))
        let hostWindow = makeWindow(host)
        defer { hostWindow.contentView = nil }
        func item() throws -> AnyView {
            let items = Update.ensure {
                host.viewGraph.addPreference(ToolbarPreferenceKey.self)
                host.updateGraph()
                return host.viewGraph.preferenceValues()[ToolbarPreferenceKey.self].value
            }
            return AnyView(try #require(items.first).element.view)
        }
        let itemHost = NSHostingView(rootView: try item())
        let window = makeWindow(itemHost)
        defer { window.contentView = nil }
        let field = try #require(searchField(in: itemHost))

        try body(search, field, window) {
            for _ in 0 ..< 3 {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
                host.layoutSubtreeIfNeeded()
                itemHost.rootView = try item()
                itemHost.layoutSubtreeIfNeeded()
            }
            #expect(searchField(in: itemHost) === field)
        }
    }

    private func type(_ letters: String, into field: NSSearchField) {
        (field.currentEditor() as? NSTextView)?.insertText(
            letters, replacementRange: NSRange(location: NSNotFound, length: 0)
        )
    }

    @Test
    func focusingTheFieldStartsASearchAndKeepsTheCursor() throws {
        try withSearchField { search, field, window, refresh in
            #expect(search.isSearching == false)
            window.makeFirstResponder(field)
            type("ab", into: field)
            field.currentEditor()?.selectedRange = NSRange(location: 1, length: 0)
            try refresh()
            #expect(search.isSearching)
            #expect(field.currentEditor() != nil)
            #expect(field.currentEditor()?.selectedRange.location == 1)
            #expect(field.stringValue == "ab")
        }
    }

    @Test
    func dismissingClearsTheFieldAndGivesUpTheFocus() throws {
        try withSearchField { search, field, window, refresh in
            window.makeFirstResponder(field)
            type("ab", into: field)
            try refresh()
            try #require(search.dismiss)()
            try refresh()
            #expect(search.text == "")
            #expect(field.stringValue == "")
            #expect(field.currentEditor() == nil)
            #expect(search.isSearching == false)
        }
    }

    @Test
    func theFocusStateFollowsTheSearchFieldAndMovesIt() throws {
        try withSearchField { search, field, window, refresh in
            try #require(search.setFocused)(true)
            try refresh()
            #expect(field.currentEditor() != nil)
            #expect(search.isFocused)
            window.makeFirstResponder(nil)
            try refresh()
            #expect(search.isFocused == false)
        }
    }
}
#endif
