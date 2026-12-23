//
//  SearchModifiers.swift
//  OpenSwiftUI

public import OpenSwiftUICore

/// The placement of a search field in a view hierarchy.
@available(OpenSwiftUI_v3_0, *)
public struct SearchFieldPlacement: Sendable {
    package enum Role: Equatable, Sendable {
        case automatic
    }

    package var role: Role

    package init(role: Role) {
        self.role = role
    }

    /// Places the search field automatically based on the surrounding context.
    public static var automatic: SearchFieldPlacement {
        SearchFieldPlacement(role: .automatic)
    }
}

@available(OpenSwiftUI_v3_0, *)
struct SearchCompletionTraitKey: _ViewTraitKey {
    static var defaultValue: String? { nil }

    typealias Value = String?
}

@available(*, unavailable)
extension SearchCompletionTraitKey: Sendable {}

@available(OpenSwiftUI_v4_0, *)
struct SearchSuggestionsModifier<S: View>: ViewModifier {
    let suggestions: S

    nonisolated init(suggestions: S) {
        self.suggestions = suggestions
    }

    // Pass-through stub until native AppKit search UI renders suggestions.
    func body(content: Content) -> some View {
        content
    }
}

@available(OpenSwiftUI_v5_0, *)
struct SearchableEditableTokensModifier<C, T>: ViewModifier
where C: RandomAccessCollection, C: RangeReplaceableCollection, T: View, C.Element: Identifiable {
    let text: Binding<String>
    let editableTokens: Binding<C>
    let isPresented: Binding<Bool>
    let placement: SearchFieldPlacement
    let prompt: Text?
    let token: (Binding<C.Element>) -> T

    nonisolated init(
        text: Binding<String>,
        editableTokens: Binding<C>,
        isPresented: Binding<Bool>,
        placement: SearchFieldPlacement,
        prompt: Text?,
        token: @escaping (Binding<C.Element>) -> T
    ) {
        self.text = text
        self.editableTokens = editableTokens
        self.isPresented = isPresented
        self.placement = placement
        self.prompt = prompt
        self.token = token
    }

    // Pass-through stub until native AppKit search UI hosts the field.
    func body(content: Content) -> some View {
        content
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Associates a completion string with a search suggestion view.
    nonisolated public func searchCompletion(_ completion: String) -> some View {
        _trait(SearchCompletionTraitKey.self, completion)
    }
}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Configures search suggestions for a searchable view.
    nonisolated public func searchSuggestions<S: View>(
        @ViewBuilder _ suggestions: () -> S
    ) -> some View {
        modifier(SearchSuggestionsModifier(suggestions: suggestions()))
    }
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Marks this view as searchable with editable tokens and programmatic presentation.
    nonisolated public func searchable<C, T>(
        text: Binding<String>,
        editableTokens: Binding<C>,
        isPresented: Binding<Bool>,
        placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View
    where C: RandomAccessCollection, C: RangeReplaceableCollection, T: View, C.Element: Identifiable {
        modifier(
            SearchableEditableTokensModifier(
                text: text,
                editableTokens: editableTokens,
                isPresented: isPresented,
                placement: placement,
                prompt: prompt,
                token: token
            )
        )
    }
}
