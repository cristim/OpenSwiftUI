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

    // A split view nested in a column or an inspector must not size it.
    static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs) {
        inputs.preferences.remove(SplitColumnWidthKey.self)
        inputs.preferences.remove(InspectorColumnWidthKey.self)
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
        splitViewSize(proposal)
    }
}

func splitViewSize(_ proposal: ProposedViewSize) -> CGSize {
    // The size for an unspecified proposal is our choice.
    CGSize(
        width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 900,
        height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? 450
    )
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

    var sideIndex = 0

    // Zero for a collapsed pane, which keeps its frame.
    private var sideWidth: CGFloat {
        guard arrangedSubviews.indices.contains(sideIndex) else { return 0 }
        let side = arrangedSubviews[sideIndex]
        return isSubviewCollapsed(side) ? 0 : side.frame.width
    }

    // The divider is tracked inside this call.
    override func mouseDown(with event: NSEvent) {
        let width = sideWidth
        super.mouseDown(with: event)
        if sideWidth != width {
            userMovedDivider = true
        }
    }
}

// NSSplitViewItemUnspecifiedDimension, which Darling's headers and Apple's name differently in Swift.
private let unspecifiedThickness: CGFloat = -1
private func maximumThickness(_ width: CGFloat?) -> CGFloat {
    width.flatMap { $0.isFinite ? $0 : nil } ?? unspecifiedThickness
}

/// Two panes in hosting views of their own. The side pane collapses and has an ideal width.
@available(OpenSwiftUI_v4_0, *)
@preconcurrency
@MainActor
class AppKitSidePaneCoordinator: NSObject {
    private(set) lazy var controller: NSSplitViewController = self.makeController()
    private(set) var panes: [NSHostingController<AnyView>] = []
    private(set) var sideItem: NSSplitViewItem!
    private let splitView = ColumnSplitView(frame: .zero)
    private var idealWidth: CGFloat?
    private var appliedWidth: CGFloat?
    // The ideal and the split view width of the last attempt.
    private var attemptedWidth: [CGFloat] = []
    // The state last taken from the binding or written to it.
    private var isSideCollapsed = false

    var sideIndex: Int { 0 }

    var defaultWidth: SplitColumnWidth { SplitColumnWidth(min: 140, ideal: 200, max: nil) }

    func makeController() -> NSSplitViewController { NSSplitViewController() }

    func root(_ content: AnyView, pane: Int) -> AnyView { content }

    /// Writes the binding after the user has shown or hidden the side pane.
    func write(isSideCollapsed: Bool) {}

    func makeView(
        contents: [AnyView],
        isSideCollapsed: Bool,
        makeSideItem: (NSViewController) -> NSSplitViewItem
    ) -> NSView {
        // The hosts are made here, during the representable's update, which is what
        // connects them to its preference bridge.
        panes = contents.enumerated().map { NSHostingController(rootView: root($1, pane: $0)) }
        // The split view sizes the panes, not their content.
        panes.forEach { $0.sizingOptions = [] }
        // The controller sets the orientation only of a split view it made itself.
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        splitView.sideIndex = sideIndex
        controller.splitView = splitView
        let items = panes.enumerated().map { index, pane in
            index == sideIndex ? makeSideItem(pane) : NSSplitViewItem(viewController: pane)
        }
        sideItem = items[sideIndex]
        self.isSideCollapsed = isSideCollapsed
        // Set before the controller's view exists, so that the pane is never laid out open.
        sideItem.isCollapsed = isSideCollapsed
        items.forEach { controller.addSplitViewItem($0) }
        let view: NSView = controller.view
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(splitViewDidResize(_:)),
            // Darling's AppKit declares the constant as a plain string.
            name: .init("NSSplitViewDidResizeSubviewsNotification"),
            object: splitView
        )
        return view
    }

    func update(contents: [AnyView], environment: EnvironmentValues, transaction: Transaction) {
        for (index, content) in contents.enumerated() {
            panes[index].host.environmentOverride = environment
            panes[index].host.setRootView(root(content, pane: index), transaction: transaction)
        }
    }

    func setSideCollapsed(_ collapsed: Bool) {
        guard collapsed != sideItem.isCollapsed else { return }
        // Recorded first: collapsing posts the resize notification before it returns.
        isSideCollapsed = collapsed
        sideItem.isCollapsed = collapsed
    }

    func setSideWidth(_ width: SplitColumnWidth?) {
        let width = width ?? defaultWidth
        // A default minimum above the ideal would let the ideal hide the pane.
        sideItem.minimumThickness = width.min ?? min(140, width.ideal)
        sideItem.maximumThickness = maximumThickness(width.max)
        idealWidth = width.ideal
        scheduleSideWidth()
    }

    // A turn later: the caller can be inside a layout pass.
    private func scheduleSideWidth() {
        DispatchQueue.main.async { [weak self] in
            self?.applySideWidth()
        }
    }

    private func applySideWidth() {
        let ideal = idealWidth ?? defaultWidth.ideal
        // Moving the divider shows a collapsed neighbor, so a hidden pane waits until it is shown.
        guard !splitView.userMovedDivider, splitView.bounds.width > 0,
              controller.splitViewItems.allSatisfy({ !$0.isCollapsed }),
              appliedWidth != ideal else { return }
        // Kept within the limits: a position far below the minimum hides the pane.
        var target = ideal
        if sideItem.maximumThickness >= 0 {
            target = min(target, sideItem.maximumThickness)
        }
        target = max(target, sideItem.minimumThickness)
        // A move that ends short still posts a resize, so it is tried once for each split view width.
        let attempt = [ideal, splitView.bounds.width]
        guard attempt != attemptedWidth else { return }
        attemptedWidth = attempt
        // A trailing pane starts where the other one ends. Not from the divider's thickness,
        // which Darling declares as a method and Apple as a property.
        let position = sideIndex == 0 ? target : splitView.arrangedSubviews.reduce(-target) { $0 + $1.frame.width }
        // Called through a reference: Darling's header types the index differently, which can change its label.
        let setPosition = splitView.setPosition
        setPosition(position, 0)
        if abs(splitView.arrangedSubviews[sideIndex].frame.width - target) <= 1 {
            appliedWidth = ideal
        }
    }

    @objc private func splitViewDidResize(_ notification: Notification) {
        scheduleSideWidth()
        let collapsed = sideItem.isCollapsed
        guard collapsed != isSideCollapsed else { return }
        isSideCollapsed = collapsed
        writeSideState()
    }

    // A write made during a graph update is dropped, and a resize can be posted from one.
    private func writeSideState() {
        guard !GraphHost.isUpdating else {
            DispatchQueue.main.async { [weak self] in
                self?.writeSideState()
            }
            return
        }
        write(isSideCollapsed: isSideCollapsed)
    }
}

@available(OpenSwiftUI_v4_0, *)
final class AppKitSplitViewCoordinator: AppKitSidePaneCoordinator {
    private var visibility: Binding<NavigationSplitViewVisibility> = .constant(.all)

    func makeView(sidebar: AnyView, detail: AnyView, isSidebarCollapsed: Bool) -> NSView {
        makeView(contents: [sidebar, detail], isSideCollapsed: isSidebarCollapsed) {
            NSSplitViewItem(sidebarWithViewController: $0)
        }
    }

    func update(sidebar: AnyView, detail: AnyView, environment: EnvironmentValues, transaction: Transaction) {
        update(contents: [sidebar, detail], environment: environment, transaction: transaction)
    }

    func update(visibility: Binding<NavigationSplitViewVisibility>, isBound: Bool) {
        self.visibility = visibility
        // Without a binding the sidebar stays where the user left it.
        guard isBound else { return }
        setSideCollapsed(visibility.wrappedValue == .detailOnly)
    }

    override func root(_ content: AnyView, pane: Int) -> AnyView {
        AnyView(content.onPreferenceChange(SplitColumnWidthKey.self) { [weak self] width in
            self?.setColumnWidth(width, pane: pane)
        })
    }

    override func write(isSideCollapsed: Bool) {
        visibility.wrappedValue = isSideCollapsed ? .detailOnly : .all
    }

    private func setColumnWidth(_ width: SplitColumnWidth?, pane: Int) {
        // The detail column takes what the sidebar leaves, so only the sidebar has an ideal width.
        guard pane != sideIndex else {
            setSideWidth(width)
            return
        }
        let item = controller.splitViewItems[pane]
        item.minimumThickness = width?.min ?? unspecifiedThickness
        item.maximumThickness = maximumThickness(width?.max)
    }
}
#endif
