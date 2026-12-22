// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Dispatch
import OpenSwiftUICore

/// The columns of a navigation split view, each in a hosting view of its own.
@available(OpenSwiftUI_v4_0, *)
nonisolated struct AppKitNavigationSplitView<Sidebar: View, Detail: View>: NSViewRepresentable {
    var sidebar: Sidebar
    var detail: Detail
    // Not optional, so that the graph sees the binding and follows its state.
    @Binding var visibility: NavigationSplitViewVisibility
    var isVisibilityBound: Bool

    // Reading the whole environment makes a change to it alone reach the columns.
    @Environment(\.self) private var environment

    // The private property rules out the memberwise initializer.
    init(sidebar: Sidebar, detail: Detail, visibility: Binding<NavigationSplitViewVisibility>, isVisibilityBound: Bool) {
        self.sidebar = sidebar
        self.detail = detail
        self._visibility = visibility
        self.isVisibilityBound = isVisibilityBound
    }

    @MainActor
    func makeCoordinator() -> AppKitSplitViewCoordinator {
        AppKitSplitViewCoordinator()
    }

    @MainActor
    func makeNSView(context: Context) -> NSView {
        context.coordinator.makeView(
            sidebar: AnyView(sidebar),
            detail: AnyView(detail),
            isSidebarCollapsed: visibility == .detailOnly
        )
    }

    @MainActor
    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.update(
            sidebar: AnyView(sidebar),
            detail: AnyView(detail),
            environment: environment,
            transaction: context.transaction
        )
        context.coordinator.update(visibility: $visibility, isBound: isVisibilityBound)
    }

    @MainActor
    static func dismantleNSView(_ view: NSView, coordinator: AppKitSplitViewCoordinator) {
        NotificationCenter.default.removeObserver(coordinator)
    }

    @MainActor
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSView, context: Context) -> CGSize? {
        // The size for an unspecified proposal is our choice.
        CGSize(
            width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 900,
            height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? 450
        )
    }
}

@available(OpenSwiftUI_v4_0, *)
@preconcurrency
@MainActor
final class AppKitSplitViewCoordinator: NSObject {
    private let controller = NSSplitViewController()
    private var columns: [NSHostingController<AnyView>] = []
    private var sidebarItem: NSSplitViewItem!
    private var visibility: Binding<NavigationSplitViewVisibility> = .constant(.all)
    // The state last taken from the binding or written to it.
    private var isSidebarCollapsed = false

    func makeView(sidebar: AnyView, detail: AnyView, isSidebarCollapsed: Bool) -> NSView {
        // The hosts are made here, during the representable's update, which is what
        // connects them to its preference bridge.
        columns = [sidebar, detail].map { NSHostingController(rootView: $0) }
        // The split view sizes the columns, not their content.
        columns.forEach { $0.sizingOptions = [] }
        sidebarItem = NSSplitViewItem(sidebarWithViewController: columns[0])
        self.isSidebarCollapsed = isSidebarCollapsed
        // Set before the controller's view exists, so that the sidebar is never laid out open.
        sidebarItem.isCollapsed = isSidebarCollapsed
        controller.addSplitViewItem(sidebarItem)
        controller.addSplitViewItem(NSSplitViewItem(viewController: columns[1]))
        let view: NSView = controller.view
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(splitViewDidResize(_:)),
            name: NSSplitView.didResizeSubviewsNotification,
            object: controller.splitView
        )
        return view
    }

    func update(sidebar: AnyView, detail: AnyView, environment: EnvironmentValues, transaction: Transaction) {
        for (column, root) in zip(columns, [sidebar, detail]) {
            column.host.environmentOverride = environment
            column.host.setRootView(root, transaction: transaction)
        }
    }

    func update(visibility: Binding<NavigationSplitViewVisibility>, isBound: Bool) {
        self.visibility = visibility
        // Without a binding the sidebar stays where the user left it.
        guard isBound else { return }
        let collapsed = visibility.wrappedValue == .detailOnly
        guard collapsed != sidebarItem.isCollapsed else { return }
        // Recorded first: collapsing posts the resize notification before it returns.
        isSidebarCollapsed = collapsed
        sidebarItem.isCollapsed = collapsed
    }

    @objc private func splitViewDidResize(_ notification: Notification) {
        let collapsed = sidebarItem.isCollapsed
        guard collapsed != isSidebarCollapsed else { return }
        isSidebarCollapsed = collapsed
        writeVisibility()
    }

    // A write made during a graph update is dropped, and a resize can be posted from one.
    private func writeVisibility() {
        guard !GraphHost.isUpdating else {
            DispatchQueue.main.async { [weak self] in
                self?.writeVisibility()
            }
            return
        }
        visibility.wrappedValue = isSidebarCollapsed ? .detailOnly : .all
    }
}
#endif
