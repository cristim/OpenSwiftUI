// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Dispatch
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

/// A child of a tab view, under an identity that no other child has.
@available(OpenSwiftUI_v1_0, *)
struct TabChild: Identifiable {
    let id: AnyHashable
    let element: _VariadicView.Children.Element
}

/// The tabs of a tab view, each in a hosting view of its own.
@available(OpenSwiftUI_v1_0, *)
nonisolated struct AppKitTabView: NSViewRepresentable {
    var children: [TabChild]
    var titles: [AnyHashable: String]

    // Reading the whole environment makes a change to it alone reach the tabs.
    @Environment(\.self) private var environment

    // The private property rules out the memberwise initializer.
    init(children: [TabChild], titles: [AnyHashable: String]) {
        self.children = children
        self.titles = titles
    }

    @MainActor
    func makeCoordinator() -> AppKitTabViewCoordinator {
        AppKitTabViewCoordinator()
    }

    @MainActor
    func makeNSView(context: Context) -> NSTabView {
        context.coordinator.makeView()
    }

    @MainActor
    func updateNSView(_ view: NSTabView, context: Context) {
        context.coordinator.update(
            tabs: children.map { (id: $0.id, content: AnyView($0.element)) },
            titles: titles,
            environment: environment,
            transaction: context.transaction
        )
    }

    @MainActor
    static func dismantleNSView(_ view: NSTabView, coordinator: AppKitTabViewCoordinator) {
        coordinator.dismantle()
    }

    @MainActor
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTabView, context: Context) -> CGSize? {
        // The size for an unspecified proposal is our choice.
        CGSize(
            width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 500,
            height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? 300
        )
    }
}

@available(OpenSwiftUI_v1_0, *)
@preconcurrency
@MainActor
final class AppKitTabViewCoordinator: NSObject {
    private struct Tab {
        let id: AnyHashable
        let item: NSTabViewItem
        let host: NSHostingView<AnyView>
    }

    let tabView = NSTabView(frame: .zero)
    private var tabs: [Tab] = []
    // Removed tabs whose hosts are still to be hidden.
    private var removedTabs: [Tab] = []
    private var selectedID: AnyHashable?
    // AppKit reports the selections it makes itself while items are added and removed.
    private var isApplying = false

    func makeView() -> NSTabView {
        setDelegate(self)
        return tabView
    }

    // The tab view does not retain its delegate.
    func dismantle() {
        setDelegate(nil)
    }

    func update(
        tabs contents: [(id: AnyHashable, content: AnyView)],
        titles: [AnyHashable: String],
        environment: EnvironmentValues,
        transaction: Transaction
    ) {
        if contents.map(\.id) != tabs.map(\.id) {
            setItems(contents)
        }
        for (tab, content) in zip(tabs, contents) {
            tab.host.environmentOverride = environment
            tab.host.setRootView(content.content, transaction: transaction)
            #if OPENSWIFTUI_DARLING
            tab.item.setLabel(titles[tab.id] ?? "")
            #else
            tab.item.label = titles[tab.id] ?? ""
            #endif
        }
        // Not every AppKit redraws the tabs for a new label by itself.
        tabView.needsDisplay = true
    }

    // Items are only added at the end. Darling's API notes name neither insertion nor removal, so the
    // importer may not spell them as Apple does.
    private func setItems(_ contents: [(id: AnyHashable, content: AnyView)]) {
        let ids = contents.map(\.id)
        let kept = tabs.filter { ids.contains($0.id) }
        let staying = ids.starts(with: kept.map(\.id)) ? kept : []
        let stayingIDs = staying.map(\.id)
        isApplying = true
        for tab in tabs where !stayingIDs.contains(tab.id) {
            // By selector, for the same reason.
            _ = tabView.perform(NSSelectorFromString("removeTabViewItem:"), with: tab.item)
        }
        var next = staying
        for content in contents.dropFirst(staying.count) {
            let tab = kept.first { $0.id == content.id } ?? makeTab(id: content.id, content: content.content)
            tabView.addTabViewItem(tab.item)
            next.append(tab)
        }
        removedTabs += tabs.filter { !ids.contains($0.id) }
        tabs = next
        if selectedID.map(ids.contains) != true {
            selectedID = ids.first
        }
        if let index = tabs.firstIndex(where: { $0.id == selectedID }) {
            tabView.selectTabViewItem(at: index)
        }
        isApplying = false
        showSelected()
    }

    // Made during the representable's update, which is what connects the host to its preference bridge.
    private func makeTab(id: AnyHashable, content: AnyView) -> Tab {
        let host = NSHostingView(rootView: content)
        // The tab view sizes its items.
        host.sizingOptions = []
        host.isHiddenForReuse = true
        // The type is written out: Darling's header has no nullability, so the initializer is `init!`.
        let item: NSTabViewItem = NSTabViewItem(identifier: nil)
        #if OPENSWIFTUI_DARLING
        item.setView(host)
        #else
        item.view = host
        #endif
        return Tab(id: id, item: item, host: host)
    }

    // A hidden host takes its toolbar items and other preferences out of the window.
    private func showSelected() {
        // That changes the preference bridge, so not during a graph update.
        guard !GraphHost.isUpdating else {
            DispatchQueue.main.async { [weak self] in
                self?.showSelected()
            }
            return
        }
        for tab in removedTabs {
            tab.host.isHiddenForReuse = true
        }
        removedTabs = []
        for tab in tabs {
            tab.host.isHiddenForReuse = tab.id != selectedID
        }
    }

    // Set by selector, without NSTabViewDelegate, whose methods Darling's header all requires.
    private func setDelegate(_ delegate: AnyObject?) {
        _ = tabView.perform(NSSelectorFromString("setDelegate:"), with: delegate)
    }

    @objc(tabView:didSelectTabViewItem:)
    private func didSelect(_ tabView: NSTabView, item: NSTabViewItem?) {
        guard !isApplying, let tab = tabs.first(where: { $0.item === item }) else { return }
        selectedID = tab.id
        showSelected()
    }
}
#endif
