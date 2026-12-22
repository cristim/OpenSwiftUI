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

    // A split view nested in a column must not size the column around it.
    static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs) {
        inputs.preferences.remove(SplitColumnWidthKey.self)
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

/// The object in `view` that answers an action sent to nil from outside a split view's columns:
/// for `toggleSidebar:`, the first split view controller with a sidebar.
@preconcurrency
@MainActor
func sidebarTarget(forAction action: Selector, in view: NSView) -> NSSplitViewController? {
    guard action == #selector(NSSplitViewController.toggleSidebar(_:)) else { return nil }
    if let splitView = view as? NSSplitView,
       let controller = splitView.delegate as? NSSplitViewController,
       controller.splitViewItems.contains(where: { $0.behavior == .sidebar }) {
        return controller
    }
    for subview in view.subviews {
        if let controller = sidebarTarget(forAction: action, in: subview) {
            return controller
        }
    }
    return nil
}

/// Remembers that the user moved the divider, which the resize notification cannot tell.
private final class ColumnSplitView: NSSplitView {
    private(set) var userMovedDivider = false

    // Zero for a collapsed sidebar, which keeps its frame.
    private var sidebarWidth: CGFloat {
        guard let sidebar = arrangedSubviews.first, !isSubviewCollapsed(sidebar) else { return 0 }
        return sidebar.frame.width
    }

    // The divider is tracked inside this call.
    override func mouseDown(with event: NSEvent) {
        let width = sidebarWidth
        super.mouseDown(with: event)
        if sidebarWidth != width {
            userMovedDivider = true
        }
    }
}

// NSSplitViewItemUnspecifiedDimension, which Darling's headers and Apple's name differently in Swift.
private let unspecifiedThickness: CGFloat = -1
private let defaultSidebarWidth: CGFloat = 200

@available(OpenSwiftUI_v4_0, *)
@preconcurrency
@MainActor
final class AppKitSplitViewCoordinator: NSObject {
    private let controller = NSSplitViewController()
    private var columns: [NSHostingController<AnyView>] = []
    private let splitView = ColumnSplitView(frame: .zero)
    private var sidebarItem: NSSplitViewItem!
    private var idealSidebarWidth = defaultSidebarWidth
    private var appliedSidebarWidth: CGFloat?
    // The ideal and the split view width of the last attempt.
    private var attemptedSidebarWidth: [CGFloat] = []
    private var visibility: Binding<NavigationSplitViewVisibility> = .constant(.all)
    // The state last taken from the binding or written to it.
    private var isSidebarCollapsed = false

    func makeView(sidebar: AnyView, detail: AnyView, isSidebarCollapsed: Bool) -> NSView {
        // The hosts are made here, during the representable's update, which is what
        // connects them to its preference bridge.
        columns = [sidebar, detail].enumerated().map { NSHostingController(rootView: root($1, column: $0)) }
        // The split view sizes the columns, not their content.
        columns.forEach { $0.sizingOptions = [] }
        // The controller sets the orientation only of a split view it made itself.
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        controller.splitView = splitView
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
            // Darling's AppKit declares the constant as a plain string.
            name: NSNotification.Name("NSSplitViewDidResizeSubviewsNotification"),
            object: splitView
        )
        return view
    }

    func update(sidebar: AnyView, detail: AnyView, environment: EnvironmentValues, transaction: Transaction) {
        for (index, content) in [sidebar, detail].enumerated() {
            columns[index].host.environmentOverride = environment
            columns[index].host.setRootView(root(content, column: index), transaction: transaction)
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

    private func root(_ content: AnyView, column: Int) -> AnyView {
        AnyView(content.onPreferenceChange(SplitColumnWidthKey.self) { [weak self] width in
            self?.setColumnWidth(width, column: column)
        })
    }

    private func setColumnWidth(_ width: SplitColumnWidth?, column: Int) {
        let item = controller.splitViewItems[column]
        let isSidebar = item === sidebarItem
        // A default minimum above the ideal would let the ideal hide the sidebar.
        item.minimumThickness = width?.min ?? (isSidebar ? min(140, width?.ideal ?? 140) : unspecifiedThickness)
        item.maximumThickness = width?.max.flatMap { $0.isFinite ? $0 : nil } ?? unspecifiedThickness
        // The detail column takes what the sidebar leaves, so only the sidebar has an ideal width.
        if isSidebar {
            idealSidebarWidth = width?.ideal ?? defaultSidebarWidth
            scheduleSidebarWidth()
        }
    }

    // A turn later: the caller can be inside a layout pass.
    private func scheduleSidebarWidth() {
        DispatchQueue.main.async { [weak self] in
            self?.applySidebarWidth()
        }
    }

    private func applySidebarWidth() {
        // Moving the divider shows a collapsed neighbor, so a hidden sidebar waits until it is shown.
        guard !splitView.userMovedDivider, splitView.bounds.width > 0,
              controller.splitViewItems.allSatisfy({ !$0.isCollapsed }),
              appliedSidebarWidth != idealSidebarWidth else { return }
        // Kept within the limits: a position far below the minimum hides the sidebar.
        var target = idealSidebarWidth
        if sidebarItem.maximumThickness >= 0 {
            target = min(target, sidebarItem.maximumThickness)
        }
        target = max(target, sidebarItem.minimumThickness)
        // A move that ends short still posts a resize, so it is tried once for each split view width.
        let attempt = [idealSidebarWidth, splitView.bounds.width]
        guard attempt != attemptedSidebarWidth else { return }
        attemptedSidebarWidth = attempt
        // Called through a reference: Darling's header types the index differently, which can change its label.
        let setPosition = splitView.setPosition
        setPosition(target, 0)
        if let width = splitView.arrangedSubviews.first?.frame.width, abs(width - target) <= 1 {
            appliedSidebarWidth = idealSidebarWidth
        }
    }

    @objc private func splitViewDidResize(_ notification: Notification) {
        scheduleSidebarWidth()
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
