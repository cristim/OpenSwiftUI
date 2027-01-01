//
//  SearchUnavailableContent.swift
//  OpenSwiftUI

public import OpenSwiftUICore

// GUESS: the wording and the symbol.

/// The views of a `ContentUnavailableView` for a search without results.
@available(OpenSwiftUI_v5_0, *)
public struct SearchUnavailableContent {
    /// The title and symbol.
    public nonisolated struct Label: View {
        let text: String?

        var title: String {
            if let text, !text.isEmpty { "Nothing found for “\(text)”" } else { "Nothing found" }
        }

        @MainActor
        public var body: some View {
            OpenSwiftUI.Label(title, systemImage: "magnifyingglass")
        }
    }

    /// The advice below the title.
    public nonisolated struct Description: View {
        @MainActor
        public var body: some View {
            Text("Try a different search.")
        }
    }

    /// There are no actions.
    public nonisolated struct Actions: View {
        @MainActor
        public var body: some View {
            EmptyView()
        }
    }
}

@available(*, unavailable)
extension SearchUnavailableContent.Label: Sendable {}

@available(*, unavailable)
extension SearchUnavailableContent.Description: Sendable {}

@available(*, unavailable)
extension SearchUnavailableContent.Actions: Sendable {}

@available(OpenSwiftUI_v5_0, *)
extension ContentUnavailableView
    where Label == SearchUnavailableContent.Label, Description == SearchUnavailableContent.Description,
    Actions == SearchUnavailableContent.Actions {
    /// Says that a search found nothing.
    nonisolated public static var search: ContentUnavailableView<Label, Description, Actions> {
        makeSearch(text: nil)
    }

    /// Says that a search for `text` found nothing.
    nonisolated public static func search(text: String) -> ContentUnavailableView<Label, Description, Actions> {
        makeSearch(text: text)
    }

    nonisolated private static func makeSearch(
        text: String?
    ) -> ContentUnavailableView<Label, Description, Actions> {
        ContentUnavailableView {
            SearchUnavailableContent.Label(text: text)
        } description: {
            SearchUnavailableContent.Description()
        } actions: {
            SearchUnavailableContent.Actions()
        }
    }
}
