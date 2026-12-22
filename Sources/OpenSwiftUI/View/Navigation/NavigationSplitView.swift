// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

/// A view that presents a sidebar column beside a detail column.
///
/// Only the two column forms are provided.
@available(OpenSwiftUI_v4_0, *)
nonisolated public struct NavigationSplitView<Sidebar, Content, Detail>: View where Sidebar: View, Content: View, Detail: View {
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

    @MainActor
    @preconcurrency
    public var body: some View {
        AppKitNavigationSplitView(sidebar: sidebar, detail: detail)
    }
}

@available(*, unavailable)
extension NavigationSplitView: Sendable {}
#endif
