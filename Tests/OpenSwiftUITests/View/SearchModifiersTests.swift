//
//  SearchModifiersTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
#endif
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct SearchModifiersTests {
    private struct SampleToken: Identifiable {
        let id: String
    }

    @Test
    func placementAndCompletionTrait() throws {
        #expect(SearchFieldPlacement.automatic.role == .automatic)
        #expect(SearchCompletionTraitKey.defaultValue == nil)

        let view = Text("Sans").searchCompletion("Sans Serif")
        let modified = try #require(
            view as? ModifiedContent<Text, _TraitWritingModifier<SearchCompletionTraitKey>>
        )
        #expect(modified.modifier.value == "Sans Serif")
    }

    @Test
    func searchSuggestionsWrapsModifier() throws {
        let view = Text("Fonts").searchSuggestions {
            Text("Mono").searchCompletion("Monospace")
        }
        let modified = try #require(
            view as? ModifiedContent<
                Text,
                SearchSuggestionsModifier<ModifiedContent<Text, _TraitWritingModifier<SearchCompletionTraitKey>>>
            >
        )
        #expect(modified.modifier.suggestions.modifier.value == "Monospace")
    }

    @Test
    func searchableEditableTokensWrapsModifier() throws {
        let view = Text("Fonts").searchable(
            text: .constant("hel"),
            editableTokens: .constant([SampleToken(id: "serif")]),
            isPresented: .constant(true),
            placement: .automatic,
            prompt: Text("Search fonts")
        ) { token in
            Text(token.wrappedValue.id)
        }
        let modified = try #require(
            view as? ModifiedContent<Text, SearchableEditableTokensModifier<[SampleToken], Text>>
        )
        #expect(modified.modifier.text.wrappedValue == "hel")
        #expect(modified.modifier.editableTokens.wrappedValue.map(\.id) == ["serif"])
        #expect(modified.modifier.isPresented.wrappedValue == true)
        #expect(modified.modifier.placement.role == .automatic)
        #expect(modified.modifier.prompt == Text("Search fonts"))
        #expect(modified.modifier.token(.constant(SampleToken(id: "serif"))) == Text(verbatim: "serif"))

        let defaultedView = Text("Fonts").searchable(
            text: .constant(""),
            editableTokens: .constant([SampleToken]()),
            isPresented: .constant(false)
        ) { token in
            Text(token.wrappedValue.id)
        }
        let defaulted = try #require(
            defaultedView as? ModifiedContent<Text, SearchableEditableTokensModifier<[SampleToken], Text>>
        )
        #expect(defaulted.modifier.placement.role == .automatic)
        #expect(defaulted.modifier.prompt == nil)
    }

    #if os(macOS)
    @Test(.disabled(if: attributeGraphVendor == .oag))
    func searchableShowsASearchFieldInTheToolbar() throws {
        final class Box { var text = "old" }
        let box = Box()
        let text = Binding(get: { box.text }, set: { box.text = $0 })
        let host = NSHostingView(rootView: Color.red.searchable(text: text, prompt: "Find"))
        let items = Update.ensure {
            host.viewGraph.addPreference(ToolbarPreferenceKey.self)
            host.updateGraph()
            return host.viewGraph.preferenceValues()[ToolbarPreferenceKey.self].value
        }
        let item = try #require(items.first)
        #expect(items.count == 1)

        let (window, _, field) = try hostedSearchField(item.element.view)
        defer { window.contentView = nil }
        #expect(field.placeholderString == "Find")
        #expect(field.stringValue == "old")

        field.stringValue = "new"
        (field.delegate as? any NSSearchFieldDelegate)?.controlTextDidChange?(
            Notification(name: NSControl.textDidChangeNotification, object: field)
        )
        #expect(box.text == "new")
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func searchableEditableTokensShowsASearchFieldInTheToolbar() throws {
        final class Box {
            var text = "old"
            var tokens = [SampleToken(id: "serif")]
        }
        let box = Box()
        let tokens = Binding(get: { box.tokens }, set: { box.tokens = $0 })
        // A new text binding each time, so that the update sees the changed value.
        func makeView() -> some View {
            Color.red.searchable(
                text: Binding(get: { box.text }, set: { box.text = $0 }),
                editableTokens: tokens,
                isPresented: .constant(false),
                prompt: Text("Find")
            ) { token in
                Text(token.wrappedValue.id)
            }
        }
        let host = NSHostingView(rootView: makeView())
        func toolbarItems() -> [ToolbarPreferenceKey.Item] {
            Update.ensure {
                host.viewGraph.addPreference(ToolbarPreferenceKey.self)
                host.updateGraph()
                return host.viewGraph.preferenceValues()[ToolbarPreferenceKey.self].value
            }
        }
        let items = toolbarItems()
        #expect(items.count == 1)

        let item = try #require(items.first)
        let (window, itemHost, field) = try hostedSearchField(item.element.view)
        defer { window.contentView = nil }
        #expect(field.placeholderString == "Find")
        #expect(field.stringValue == "old")

        field.stringValue = "typed"
        (field.delegate as? any NSSearchFieldDelegate)?.controlTextDidChange?(
            Notification(name: NSControl.textDidChangeNotification, object: field)
        )
        #expect(box.text == "typed")

        box.text = "set by the app"
        host.rootView = makeView()
        itemHost.rootView = try #require(toolbarItems().first).element.view
        itemHost.layoutSubtreeIfNeeded()
        #expect(field.stringValue == "set by the app")
        #expect(box.tokens.map(\.id) == ["serif"])
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func returnInTheSearchFieldRunsOnlyTheSearchAction() throws {
        var searches = 0
        var others = 0
        func submit(_ view: some View) throws {
            let (window, _, field) = try hostedSearchField(try toolbarView(of: view))
            defer { window.contentView = nil }
            field.stringValue = "query"
            window.makeFirstResponder(field)
            let editor = try #require(field.currentEditor() as? NSTextView)
            editor.insertNewline(nil)
        }
        let base = Color.red.searchable(text: .constant(""), prompt: "Find")
        try submit(base.onSubmit(of: .search) { searches += 1 }.onSubmit { others += 1 })
        #expect(searches == 1)
        try submit(base.onSubmit { others += 1 }.onSubmit(of: .search) { searches += 1 })
        #expect(searches == 2)
        try submit(base.onSubmit { others += 1 })
        #expect(searches == 2)
        #expect(others == 0)
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func submitHasTheTextAndLosingFocusDoesNotSubmit() throws {
        final class Box {
            var text = ""
            var submitted: [String] = []
        }
        let box = Box()
        let view = Color.red
            .searchable(text: Binding(get: { box.text }, set: { box.text = $0 }), prompt: "Find")
            .onSubmit(of: .search) { box.submitted.append(box.text) }
        let (window, _, field) = try hostedSearchField(try toolbarView(of: view))
        defer { window.contentView = nil }

        window.makeFirstResponder(field)
        field.stringValue = "query"
        window.makeFirstResponder(nil)
        #expect(box.submitted == [])

        // No change notification here, so the binding gets the text from the action.
        field.stringValue = "serif"
        _ = field.sendAction(field.action, to: field.target)
        #expect(box.submitted == ["serif"])

        field.stringValue = ""
        _ = field.sendAction(field.action, to: field.target)
        #expect(box.text == "")
        #expect(box.submitted == ["serif"])
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func isPresentedMovesTheFocusAndFollowsTheUser() throws {
        var isPresented = true
        var text = ""
        var searches = 0
        func makeView() -> some View {
            Color.red
                .searchable(
                    text: Binding(get: { text }, set: { text = $0 }),
                    isPresented: Binding(get: { isPresented }, set: { isPresented = $0 }),
                    prompt: "Find"
                )
                .onSubmit(of: .search) { searches += 1 }
        }
        func wait() {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        let (window, itemHost, field) = try hostedSearchField(try toolbarView(of: makeView()))
        defer { window.contentView = nil }
        wait()
        #expect(field.currentEditor() != nil)

        isPresented = false
        itemHost.rootView = try toolbarView(of: makeView())
        itemHost.layoutSubtreeIfNeeded()
        wait()
        #expect(field.currentEditor() == nil)

        // The mouse up is queued first, as mouse down tracks the mouse until it gets one.
        func mouse(_ type: NSEvent.EventType) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(
                with: type,
                location: field.convert(NSPoint(x: field.bounds.midX, y: field.bounds.midY), to: nil),
                modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 0
            ))
        }
        NSApplication.shared.postEvent(try mouse(.leftMouseUp), atStart: true)
        field.mouseDown(with: try mouse(.leftMouseDown))
        #expect(isPresented)

        // Presented already: a move does not take the focus back from where the user put it.
        itemHost.rootView = try toolbarView(of: makeView())
        itemHost.layoutSubtreeIfNeeded()
        wait()
        window.makeFirstResponder(nil)
        window.contentView = nil
        window.contentView = itemHost
        wait()
        #expect(field.currentEditor() == nil)

        // An empty field sends the action too, and that alone ends nothing (the magnifier: not measured).
        isPresented = true
        _ = field.sendAction(field.action, to: field.target)
        #expect(isPresented)

        // The cancel button leaves the field empty and sends the action.
        text = "serif"
        field.stringValue = ""
        _ = field.sendAction(field.action, to: field.target)
        #expect(!isPresented)
        #expect(searches == 0)
    }

    private func toolbarView(of view: some View) throws -> AnyView {
        let host = NSHostingView(rootView: view)
        let items = Update.ensure {
            host.viewGraph.addPreference(ToolbarPreferenceKey.self)
            host.updateGraph()
            return host.viewGraph.preferenceValues()[ToolbarPreferenceKey.self].value
        }
        let item = try #require(items.first)
        // With an id, the field stays the same one when other toolbar items change.
        #expect(item.element.id != nil)
        return AnyView(item.element.view)
    }

    private func hostedSearchField<Content: View>(
        _ view: Content
    ) throws -> (NSWindow, NSHostingView<Content>, NSSearchField) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let itemHost = NSHostingView(rootView: view)
        window.contentView = itemHost
        itemHost.layoutSubtreeIfNeeded()
        func searchField(in view: NSView) -> NSSearchField? {
            (view as? NSSearchField) ?? view.subviews.lazy.compactMap { searchField(in: $0) }.first
        }
        return (window, itemHost, try #require(searchField(in: itemHost)))
    }
    #endif
}
