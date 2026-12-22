// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

/// A view that shows one of its child views at a time, chosen with tabs.
///
/// Only the form without a selection binding is provided.
@available(OpenSwiftUI_v1_0, *)
nonisolated public struct TabView<SelectionValue, Content>: View where SelectionValue: Hashable, Content: View {
    private var content: Content

    @MainActor
    @preconcurrency
    public var body: some View {
        _VariadicView.Tree(TabViewRoot()) { content }
    }
}

@available(*, unavailable)
extension TabView: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension TabView where SelectionValue == Int {
    /// Creates a tab view whose selection it keeps itself.
    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct TabViewRoot: _VariadicView.UnaryViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        ResolvedTabView(children: children)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ResolvedTabView {
    @State private var titles: [AnyHashable: String] = [:]
    let children: _VariadicView.Children

    nonisolated init(children: _VariadicView.Children) {
        self.children = children
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ResolvedTabView: View {
    var body: some View {
        // Child IDs can repeat, as between two ForEach over the same values.
        var occurrences: [AnyHashable: Int] = [:]
        let tabs = children.map { child -> TabChild in
            let occurrence = occurrences[child.id, default: 0]
            occurrences[child.id] = occurrence + 1
            return TabChild(id: AnyHashable([child.id, AnyHashable(occurrence)]), element: child)
        }
        // The labels are read here, not in the tabs' hosts, because a hidden host does not update.
        // The preference action is inside the background so that a tab view in a tab cannot reach it.
        AppKitTabView(children: tabs, titles: titles)
            .background(
                ZStack {
                    ForEach(tabs) { tab in
                        Color.clear.modifier(
                            TabTitleReader(id: tab.id, label: tab.element[TabItemTraitKey.self] ?? AnyView(EmptyView()))
                        )
                    }
                }
                .onPreferenceChange(TabTitlesKey.self) { titles = $0 },
                alignment: .center
            )
    }
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Sets the label of this view's tab in a ``TabView``.
    @available(iOS, deprecated: 100000.0, message: "Use `Tab(title:image:value:content:)` and related initializers instead")
    @available(macOS, deprecated: 100000.0, message: "Use `Tab(title:image:value:content:)` and related initializers instead")
    @available(tvOS, deprecated: 100000.0, message: "Use `Tab(title:image:value:content:)` and related initializers instead")
    @available(watchOS, deprecated: 100000.0, message: "Use `Tab(title:image:value:content:)` and related initializers instead")
    nonisolated public func tabItem<V>(@ViewBuilder _ label: () -> V) -> some View where V: View {
        _trait(TabItemTraitKey.self, AnyView(label()))
    }
}

struct TabItemTraitKey: _ViewTraitKey {
    static var defaultValue: AnyView? { nil }
}
#endif
