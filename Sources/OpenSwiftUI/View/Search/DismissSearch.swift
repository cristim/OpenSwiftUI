//
//  DismissSearch.swift
//  OpenSwiftUI

public import OpenSwiftUICore

/// An action that ends the current search.
@available(OpenSwiftUI_v3_0, *)
public struct DismissSearchAction {
    let search: PresentedSearch?

    /// Ends the search. Outside of a searchable view nothing happens.
    @MainActor
    @preconcurrency
    public func callAsFunction() {
        search?.dismiss()
    }
}

@available(*, unavailable)
extension DismissSearchAction: Sendable {}

/// The search that an action ends. One object for each searchable view, so that the environment of the content
/// stays equal while the user types.
final class PresentedSearch {
    var text: Binding<String>
    var isPresented: Binding<Bool>

    init(text: Binding<String>, isPresented: Binding<Bool>) {
        self.text = text
        self.isPresented = isPresented
    }

    func dismiss() {
        // Writing an unchanged value would still run the setter of an app's own binding.
        if !text.wrappedValue.isEmpty { text.wrappedValue = "" }
        if isPresented.wrappedValue { isPresented.wrappedValue = false }
    }
}

private struct IsSearchingKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

private struct DismissSearchKey: EnvironmentKey {
    static var defaultValue: DismissSearchAction { DismissSearchAction(search: nil) }
}

@available(OpenSwiftUI_v3_0, *)
extension EnvironmentValues {
    /// Whether the person is searching in the enclosing searchable view.
    public internal(set) var isSearching: Bool {
        get { self[IsSearchingKey.self] }
        set { self[IsSearchingKey.self] = newValue }
    }

    /// Ends the search of the enclosing searchable view.
    public internal(set) var dismissSearch: DismissSearchAction {
        get { self[DismissSearchKey.self] }
        set { self[DismissSearchKey.self] = newValue }
    }
}

/// Tells the content of a searchable view whether a search is going on, and lets it end the search.
@available(OpenSwiftUI_v3_0, *)
nonisolated struct SearchStateModifier: ViewModifier {
    let text: Binding<String>
    let isPresented: Binding<Bool>
    @State private var box = Box()

    private final class Box {
        var search: PresentedSearch?
    }

    @MainActor
    func body(content: Content) -> some View {
        let search = box.search ?? PresentedSearch(text: text, isPresented: isPresented)
        search.text = text
        search.isPresented = isPresented
        box.search = search
        // Known deviation: after a Return or a move of the focus elsewhere with an empty field, and with the
        // app's own changes of the text, this may differ from Apple's `isSearching`.
        return content
            .environment(\.isSearching, isPresented.wrappedValue || !text.wrappedValue.isEmpty)
            .environment(\.dismissSearch, DismissSearchAction(search: search))
    }
}
