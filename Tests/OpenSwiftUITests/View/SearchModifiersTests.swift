//
//  SearchModifiersTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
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
        #expect(modified.modifier.token(.constant(SampleToken(id: "serif"))) == Text("serif"))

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
}
