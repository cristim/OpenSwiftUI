// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUICore

/// The columns of a navigation split view, each in a hosting view of its own.
@available(OpenSwiftUI_v4_0, *)
nonisolated struct AppKitNavigationSplitView<Sidebar: View, Detail: View>: NSViewRepresentable {
    var sidebar: Sidebar
    var detail: Detail

    // Reading the whole environment makes a change to it alone reach the columns.
    @Environment(\.self) private var environment

    // The private property rules out the memberwise initializer.
    init(sidebar: Sidebar, detail: Detail) {
        self.sidebar = sidebar
        self.detail = detail
    }

    @MainActor
    func makeCoordinator() -> AppKitSplitViewCoordinator {
        AppKitSplitViewCoordinator()
    }

    @MainActor
    func makeNSView(context: Context) -> NSView {
        context.coordinator.makeView(sidebar: AnyView(sidebar), detail: AnyView(detail))
    }

    @MainActor
    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.update(
            sidebar: AnyView(sidebar),
            detail: AnyView(detail),
            environment: environment,
            transaction: context.transaction
        )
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

    func makeView(sidebar: AnyView, detail: AnyView) -> NSView {
        // The hosts are made here, during the representable's update, which is what
        // connects them to its preference bridge.
        columns = [sidebar, detail].map { NSHostingController(rootView: $0) }
        // The split view sizes the columns, not their content.
        columns.forEach { $0.sizingOptions = [] }
        controller.addSplitViewItem(NSSplitViewItem(sidebarWithViewController: columns[0]))
        controller.addSplitViewItem(NSSplitViewItem(viewController: columns[1]))
        return controller.view
    }

    func update(sidebar: AnyView, detail: AnyView, environment: EnvironmentValues, transaction: Transaction) {
        for (column, root) in zip(columns, [sidebar, detail]) {
            column.host.environmentOverride = environment
            column.host.setRootView(root, transaction: transaction)
        }
    }
}
#endif
