//
//  SearchFieldPlacement+Sidebar.swift
//  OpenSwiftUI

@available(OpenSwiftUI_v3_0, *)
extension SearchFieldPlacement {
    // Known gap: a view with a sidebar still shows the field in the toolbar, as there is no sidebar placement yet.
    // Apple documents `automatic` as the fallback where there is no sidebar.
    /// Places the search field in the sidebar.
    public static var sidebar: SearchFieldPlacement { .automatic }
}
