// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

// The styles are accepted and have no effect: the split view does not call
// makeBody, so every style looks the same.

/// A type that specifies the appearance and interaction of navigation split views.
@available(OpenSwiftUI_v4_0, *)
@preconcurrency
@MainActor
public protocol NavigationSplitViewStyle {
    /// A view that represents the body of a navigation split view.
    associatedtype Body: View

    /// Creates a view that represents the body of a navigation split view.
    @ViewBuilder
    @MainActor
    @preconcurrency
    func makeBody(configuration: Self.Configuration) -> Self.Body

    /// The properties of a navigation split view instance.
    typealias Configuration = NavigationSplitViewStyleConfiguration
}

/// The properties of a navigation split view instance.
@available(OpenSwiftUI_v4_0, *)
public struct NavigationSplitViewStyleConfiguration {}

@available(*, unavailable)
extension NavigationSplitViewStyleConfiguration: Sendable {}

/// A navigation split style that reduces the size of the detail content to make room for the other columns.
@available(OpenSwiftUI_v4_0, *)
@preconcurrency
@MainActor
public struct BalancedNavigationSplitViewStyle: NavigationSplitViewStyle {
    @preconcurrency
    @MainActor
    public init() {}

    @preconcurrency
    @MainActor
    public func makeBody(configuration: Configuration) -> some View {
        EmptyView()
    }
}

@available(*, unavailable)
extension BalancedNavigationSplitViewStyle: Sendable {}

/// A navigation split style that attempts to maintain the size of the detail content.
@available(OpenSwiftUI_v4_0, *)
@preconcurrency
@MainActor
public struct ProminentDetailNavigationSplitViewStyle: NavigationSplitViewStyle {
    @preconcurrency
    @MainActor
    public init() {}

    @preconcurrency
    @MainActor
    public func makeBody(configuration: Configuration) -> some View {
        EmptyView()
    }
}

@available(*, unavailable)
extension ProminentDetailNavigationSplitViewStyle: Sendable {}

@available(OpenSwiftUI_v4_0, *)
extension NavigationSplitViewStyle where Self == BalancedNavigationSplitViewStyle {
    /// A style that reduces the size of the detail content to make room for the other columns.
    @preconcurrency
    @MainActor
    public static var balanced: BalancedNavigationSplitViewStyle {
        BalancedNavigationSplitViewStyle()
    }
}

@available(OpenSwiftUI_v4_0, *)
extension NavigationSplitViewStyle where Self == ProminentDetailNavigationSplitViewStyle {
    /// A style that attempts to maintain the size of the detail content.
    @preconcurrency
    @MainActor
    public static var prominentDetail: ProminentDetailNavigationSplitViewStyle {
        ProminentDetailNavigationSplitViewStyle()
    }
}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Sets the style for navigation split views within this view.
    nonisolated public func navigationSplitViewStyle<S>(_ style: S) -> some View where S: NavigationSplitViewStyle {
        self
    }
}
