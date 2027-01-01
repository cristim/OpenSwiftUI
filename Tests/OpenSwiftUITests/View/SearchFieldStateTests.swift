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
        var passesIsPresented = false
        var isPresented = false
        var presentationWrites: [Bool] = []
        var textWhenUnpresented: String?
        var focusStates: [Bool] = []
        var movedFocus = false
        var setText: ((String) -> Void)?
        var shortenedText = false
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
            return searchable.searchFocused($isFocused)
        }

        @ViewBuilder
        private var searchable: some View {
            let text = Binding(get: { search.text }, set: { search.text = $0 })
            if search.passesIsPresented {
                Reader(search: search).searchable(text: text, isPresented: Binding(get: { search.isPresented }, set: {
                    search.isPresented = $0
                    search.presentationWrites.append($0)
                    if !$0 { search.textWhenUnpresented = search.text }
                }))
            } else {
                Reader(search: search).searchable(text: text, prompt: "Find")
            }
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
                .searchable(text: .constant(""), prompt: "Find")
                .modifier(RequestReader { requests.nested = $0 })
                .searchable(text: .constant(""), prompt: "Find")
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

    private struct ItemWhileSearching: View {
        let showsExtraItem: Bool
        @Environment(\.isSearching) private var isSearching

        var body: some View {
            Color.clear.toolbar {
                if isSearching {
                    ToolbarItem(id: "while-searching", showsByDefault: true) { Color.red.frame(width: 20, height: 20) }
                }
                if showsExtraItem {
                    ToolbarItem(id: "extra", showsByDefault: true) { Color.blue.frame(width: 20, height: 20) }
                }
            }
        }
    }

    private struct SearchingWindow: View {
        let search: Search
        var showsExtraItem = false
        @State private var text = ""
        @State private var isPresented = false
        @FocusState private var isFocused: Bool

        var body: some View {
            if search.focusStates.last != isFocused { search.focusStates.append(isFocused) }
            search.setText = { text = $0 }
            let presented = Binding(get: { isPresented }, set: {
                isPresented = $0
                search.presentationWrites.append($0)
            })
            return ItemWhileSearching(showsExtraItem: showsExtraItem)
                .searchable(text: $text, isPresented: presented)
                .searchFocused($isFocused)
        }
    }

    /// A field in the window's own toolbar, and another text field in the window. Another set of items makes a new
    /// toolbar, which takes the search field out and puts it back.
    private func withToolbarSearchField(
        _ body: (Search, NSSearchField, NSWindow, NSTextField, () -> Void, () -> Void) throws -> Void
    ) throws {
        let search = Search()
        let frame = NSRect(x: 0, y: 0, width: 500, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let container = NSView(frame: frame)
        let host = NSHostingView(rootView: SearchingWindow(search: search))
        host.sceneBridgingOptions = [.toolbars]
        host.frame = frame
        let other = NSTextField(frame: NSRect(x: 0, y: 0, width: 100, height: 20))
        container.addSubview(host)
        container.addSubview(other)
        window.contentView = container
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        func wait() {
            for _ in 0 ..< 3 {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
                host.layoutSubtreeIfNeeded()
            }
        }
        func searchField(in view: NSView) -> NSSearchField? {
            (view as? NSSearchField) ?? view.subviews.lazy.compactMap { searchField(in: $0) }.first
        }
        wait()
        let field = try #require(window.toolbar?.items.lazy.compactMap {
            $0.view.flatMap { searchField(in: $0) }
        }.first)
        try body(search, field, window, other, {
            host.rootView = SearchingWindow(search: search, showsExtraItem: true)
        }, wait)
    }

    @Test
    func aToolbarItemThatAppearsWithTheSearchKeepsIt() throws {
        try withToolbarSearchField { search, field, window, _, _, wait in
            #expect(window.toolbar?.items.count == 1)
            window.makeFirstResponder(field)
            wait()
            #expect(window.toolbar?.items.count == 2)
            #expect(field.window === window)
            #expect(search.presentationWrites == [true])
            #expect(field.currentEditor() != nil)
        }
    }

    @Test
    func aNewToolbarKeepsTheCaretAndTheFocusState() throws {
        try withToolbarSearchField { search, field, window, _, showExtraItem, wait in
            window.makeFirstResponder(field)
            wait()
            type("abc", into: field)
            field.currentEditor()?.selectedRange = NSRange(location: 1, length: 0)
            wait()
            showExtraItem()
            wait()
            #expect(window.toolbar?.items.count == 3)
            #expect(search.focusStates == [false, true])
            type("X", into: field)
            #expect(field.stringValue == "aXbc")
        }
    }

    @Test
    func aToolbarRefreshAlreadyQueuedKeepsANewFocus() throws {
        try withToolbarSearchField { search, field, window, _, showExtraItem, wait in
            let host = try #require(window.contentView?.subviews.first as? NSHostingView<SearchingWindow>)
            showExtraItem()
            host.layoutSubtreeIfNeeded()
            // Queues the refresh now, ahead of the report that the focus queues.
            host.sceneBridgingOptions = [.toolbars]
            window.makeFirstResponder(field)
            wait()
            #expect(window.toolbar?.items.count == 3)
            #expect(field.currentEditor() != nil)
            #expect(search.focusStates == [false, true])
        }
    }

    @Test
    func aTextShortenedDuringANewToolbarKeepsTheCaretInside() throws {
        try withToolbarSearchField { search, field, window, _, showExtraItem, wait in
            window.makeFirstResponder(field)
            wait()
            type("abc", into: field)
            wait()
            // Posted while the new toolbar is filled: after the field was moved, before it gets the focus back.
            let observer = NotificationCenter.default.addObserver(
                forName: NSToolbar.willAddItemNotification, object: nil, queue: nil
            ) { _ in
                MainActor.assumeIsolated {
                    guard !search.shortenedText else { return }
                    search.shortenedText = true
                    search.setText?("a")
                    field.stringValue = "a"
                }
            }
            defer { NotificationCenter.default.removeObserver(observer) }
            showExtraItem()
            wait()
            #expect(search.shortenedText)
            #expect(field.stringValue == "a")
            #expect(field.currentEditor()?.selectedRange.location == 1)
            #expect(field.currentEditor()?.selectedRange.length == 0)
        }
    }

    @Test
    func aNewToolbarLeavesTheFocusWhereItWent() throws {
        try withToolbarSearchField { _, field, window, other, showExtraItem, wait in
            window.makeFirstResponder(field)
            wait()
            type("ab", into: field)
            wait()
            window.makeFirstResponder(other)
            showExtraItem()
            wait()
            #expect(window.toolbar?.items.count == 3)
            #expect(other.currentEditor() != nil)
            #expect(field.currentEditor() == nil)
        }
    }

    @Test
    func anEmptyFieldLeftDuringANewToolbarEndsTheSearch() throws {
        try withToolbarSearchField { search, field, window, other, showExtraItem, wait in
            window.makeFirstResponder(field)
            wait()
            // Posted while the new toolbar is filled: after the field was moved, before it gets the focus back.
            let observer = NotificationCenter.default.addObserver(
                forName: NSToolbar.willAddItemNotification, object: nil, queue: nil
            ) { _ in
                MainActor.assumeIsolated {
                    guard !search.movedFocus else { return }
                    search.movedFocus = window.makeFirstResponder(other)
                }
            }
            defer { NotificationCenter.default.removeObserver(observer) }
            showExtraItem()
            wait()
            #expect(search.movedFocus)
            #expect(other.currentEditor() != nil)
            #expect(search.presentationWrites == [true, false])
        }
    }

    /// The searchable view and its field, each in a window: `refresh` hands the field the latest toolbar item.
    private func withSearchField(
        passesIsPresented: Bool = false,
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
        search.passesIsPresented = passesIsPresented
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
            #expect(search.isSearching == false)
        }
    }

    // As on macOS 26.7.3.
    @Test
    func leavingTheEmptyFieldEndsTheSearch() throws {
        try withSearchField { search, field, window, refresh in
            window.makeFirstResponder(field)
            try refresh()
            #expect(search.isSearching)
            window.makeFirstResponder(nil)
            try refresh()
            #expect(search.isSearching == false)
        }
    }

    @Test
    func leavingTheFieldWithTextKeepsTheSearch() throws {
        try withSearchField(passesIsPresented: true) { search, field, window, refresh in
            window.makeFirstResponder(field)
            type("ab", into: field)
            try refresh()
            window.makeFirstResponder(nil)
            try refresh()
            #expect(search.isSearching)
            #expect(search.text == "ab")
            #expect(field.stringValue == "ab")
            #expect(search.presentationWrites == [true])
        }
    }

    // As on macOS 26.7.3.
    @Test
    func escapeWithTextUnsetsIsPresentedBeforeTheText() throws {
        try withSearchField(passesIsPresented: true) { search, field, window, refresh in
            window.makeFirstResponder(field)
            type("ab", into: field)
            try refresh()
            let editor = try #require(field.currentEditor() as? NSTextView)
            editor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            try refresh()
            #expect(search.presentationWrites == [true, false])
            #expect(search.textWhenUnpresented == "ab")
            #expect(search.text == "")
        }
    }

    @Test
    func aFocusThatReturnsAtOnceKeepsTheSearch() throws {
        try withSearchField(passesIsPresented: true) { search, field, window, refresh in
            window.makeFirstResponder(field)
            try refresh()
            window.makeFirstResponder(nil)
            window.makeFirstResponder(field)
            try refresh()
            #expect(search.presentationWrites == [true])
        }
    }

    @Test
    func leavingTheEmptyFieldWritesTheAppsBindingOnce() throws {
        try withSearchField(passesIsPresented: true) { search, field, window, refresh in
            window.makeFirstResponder(field)
            try refresh()
            window.makeFirstResponder(nil)
            try refresh()
            #expect(search.presentationWrites == [true, false])
        }
    }

    // Not measured on macOS, where the field keeps its editor after Return; Darling's ends the editing.
    @Test
    func returnInTheEmptyFieldKeepsTheSearch() throws {
        try withSearchField(passesIsPresented: true) { search, field, window, refresh in
            window.makeFirstResponder(field)
            try refresh()
            let key = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36
            ))
            // Taken from the queue, so that it is the application's current event.
            NSApplication.shared.postEvent(key, atStart: true)
            window.sendEvent(try #require(NSApplication.shared.nextEvent(
                matching: .keyDown, until: Date(timeIntervalSinceNow: 1), inMode: .default, dequeue: true
            )))
            try refresh()
            #expect(search.presentationWrites == [true])
        }
    }

    @Test
    func aReplacedFieldKeepsTheSearch() throws {
        try withSearchField(passesIsPresented: true) { search, field, window, refresh in
            window.makeFirstResponder(field)
            try refresh()
            let itemHost = try #require(window.contentView as? NSHostingView<AnyView>)
            // A new identity makes a new field in place of the old one.
            itemHost.rootView = AnyView(itemHost.rootView.id(1))
            itemHost.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
            #expect(field.window == nil)
            #expect(search.presentationWrites == [true])
        }
    }
}
#endif
