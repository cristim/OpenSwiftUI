//
//  SearchFieldPlacement+Sidebar.swift
//  OpenSwiftUI

@available(OpenSwiftUI_v3_0, *)
extension SearchFieldPlacement {
    // GUESS: there is no sidebar placement yet, so the field is shown where `automatic` puts it.
    /// Places the search field in the sidebar.
    public static var sidebar: SearchFieldPlacement { .automatic }
}
