//
//  DismissSearch.swift
//  OpenSwiftUI

#if os(macOS)
import AppKit
#endif
public import OpenSwiftUICore

/// An action that ends the current search.
@available(OpenSwiftUI_v3_0, *)
public struct DismissSearchAction {
    let action: (@MainActor () -> Void)?

    /// Ends the search. Outside of a searchable view nothing happens.
    @MainActor
    @preconcurrency
    public func callAsFunction() {
        action?()
    }
}

@available(*, unavailable)
extension DismissSearchAction: Sendable {}

private struct IsSearchingKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

private struct DismissSearchKey: EnvironmentKey {
    static var defaultValue: DismissSearchAction { DismissSearchAction(action: nil) }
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
    let isPresented: Binding<Bool>?

    @MainActor
    func body(content: Content) -> some View {
        // GUESS: a search goes on while it is presented or has text; a focused, empty field does not count.
        let isSearching = isPresented?.wrappedValue == true || !text.wrappedValue.isEmpty
        return content
            .environment(\.isSearching, isSearching)
            .environment(\.dismissSearch, DismissSearchAction { [text, isPresented] in
                text.wrappedValue = ""
                isPresented?.wrappedValue = false
                resignSearchField()
            })
    }
}

@MainActor
private func resignSearchField() {
    #if os(macOS)
    // A field presented without a binding keeps the focus otherwise.
    guard let window = NSApplication.shared.keyWindow,
          let editor = window.firstResponder as? NSTextView,
          (editor.delegate as AnyObject?) is NSSearchField
    else { return }
    window.makeFirstResponder(nil)
    #endif
}
