// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

/// A view that presents a sidebar column beside a detail column.
///
/// Only the two column forms are provided.
@available(OpenSwiftUI_v4_0, *)
nonisolated public struct NavigationSplitView<Sidebar, Content, Detail>: View where Sidebar: View, Content: View, Detail: View {
    private var columnVisibility: Binding<NavigationSplitViewVisibility>?
    private var sidebar: Sidebar
    private var detail: Detail

    /// Creates a two column navigation split view.
    public init(
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) where Content == EmptyView {
        self.sidebar = sidebar()
        self.detail = detail()
    }

    /// Creates a two column navigation split view whose sidebar visibility follows a binding.
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) where Content == EmptyView {
        self.columnVisibility = columnVisibility
        self.sidebar = sidebar()
        self.detail = detail()
    }

    @MainActor
    @preconcurrency
    public var body: some View {
        AppKitNavigationSplitView(
            sidebar: sidebar,
            detail: detail,
            visibility: columnVisibility ?? .constant(.all),
            isVisibilityBound: columnVisibility != nil
        )
    }
}

@available(*, unavailable)
extension NavigationSplitView: Sendable {}
#endif
