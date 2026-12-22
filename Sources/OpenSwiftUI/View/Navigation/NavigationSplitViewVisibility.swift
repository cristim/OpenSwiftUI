// Copyright (C) 2026 Lubos Dolezel

/// The visibility of the leading columns in a navigation split view.
@available(OpenSwiftUI_v4_0, *)
public struct NavigationSplitViewVisibility: Equatable, Codable, Sendable {
    private enum Kind: String, Codable {
        case detailOnly
        case doubleColumn
        case all
    }

    private var kind: Kind

    /// Hide the leading two columns of a three-column split view, so that just the detail area shows.
    public static var detailOnly: NavigationSplitViewVisibility {
        NavigationSplitViewVisibility(kind: .detailOnly)
    }

    /// Show the content column and detail area of a three-column split view, or the sidebar column and
    /// detail area of a two-column split view.
    public static var doubleColumn: NavigationSplitViewVisibility {
        NavigationSplitViewVisibility(kind: .doubleColumn)
    }

    /// Show all the columns of a three-column split view.
    public static var all: NavigationSplitViewVisibility {
        NavigationSplitViewVisibility(kind: .all)
    }

    /// Use the default leading column visibility for the current device.
    public static var automatic: NavigationSplitViewVisibility {
        .all
    }

    // Spelled out: the synthesized operator has another symbol name.
    public static func == (lhs: NavigationSplitViewVisibility, rhs: NavigationSplitViewVisibility) -> Bool {
        lhs.kind == rhs.kind
    }
}
