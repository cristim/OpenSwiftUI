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
