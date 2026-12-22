// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Dispatch
import OpenSwiftUICore

/// The content and its inspector, each in a hosting view of its own.
@available(OpenSwiftUI_v5_0, *)
nonisolated struct AppKitInspector<Content: View, Inspector: View>: NSViewRepresentable {
    var content: Content
    var inspector: Inspector
    @Binding var isPresented: Bool

    // Reading the whole environment makes a change to it alone reach both panes.
    @Environment(\.self) private var environment

    // The private property rules out the memberwise initializer.
    init(content: Content, inspector: Inspector, isPresented: Binding<Bool>) {
        self.content = content
        self.inspector = inspector
        self._isPresented = isPresented
    }

    // An inspector nested in another one must not size it.
    static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs) {
        inputs.preferences.remove(InspectorColumnWidthKey.self)
    }

    @MainActor
    func makeCoordinator() -> AppKitInspectorCoordinator {
        AppKitInspectorCoordinator()
    }

    @MainActor
    func makeNSView(context: Context) -> NSView {
        context.coordinator.makeView(
            content: AnyView(content),
            inspector: AnyView(inspector),
            isPresented: isPresented
        )
    }

    @MainActor
    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.update(
            contents: [AnyView(content), AnyView(inspector)],
            environment: environment,
            transaction: context.transaction
        )
        context.coordinator.update(isPresented: $isPresented)
    }

    @MainActor
    static func dismantleNSView(_ view: NSView, coordinator: AppKitInspectorCoordinator) {
        NotificationCenter.default.removeObserver(coordinator)
    }

    @MainActor
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSView, context: Context) -> CGSize? {
        splitViewSize(proposal)
    }
}

// From inside an inspector the responder chain meets this controller first, which has no
// sidebar: declining the action lets it reach the split view around.
private final class InspectorSplitViewController: NSSplitViewController {
    override func responds(to selector: Selector!) -> Bool {
        selector != #selector(NSSplitViewController.toggleSidebar(_:)) && super.responds(to: selector)
    }
}

@available(OpenSwiftUI_v5_0, *)
final class AppKitInspectorCoordinator: AppKitSidePaneCoordinator {
    private var isPresented: Binding<Bool> = .constant(false)

    override var sideIndex: Int { 1 }

    // The fixed width of an AppKit inspector item.
    override var defaultWidth: SplitColumnWidth { SplitColumnWidth(min: 270, ideal: 270, max: 270) }

    override func makeController() -> NSSplitViewController { InspectorSplitViewController() }

    func makeView(content: AnyView, inspector: AnyView, isPresented: Bool) -> NSView {
        let view = makeView(contents: [content, inspector], isSideCollapsed: !isPresented) {
            // Only this factory makes an inspector: an item's behavior is read-only.
            // Darling's apinotes give it no initializer name.
            #if OPENSWIFTUI_DARLING
            return NSSplitViewItem.inspector(with: $0)
            #else
            return NSSplitViewItem(inspectorWithViewController: $0)
            #endif
        }
        // A hidden hosting view withdraws its preferences, so a closed inspector has no toolbar items.
        panes[sideIndex].host.isHiddenForReuse = !isPresented
        return view
    }

    override func root(_ content: AnyView, pane: Int) -> AnyView {
        // The request of the content beside the inspector is not for it.
        guard pane == sideIndex else { return content }
        return AnyView(content.onPreferenceChange(InspectorColumnWidthKey.self) { [weak self] width in
            self?.setSideWidth(width)
        })
    }

    func update(isPresented: Binding<Bool>) {
        self.isPresented = isPresented
        setSideCollapsed(!isPresented.wrappedValue)
    }

    override func setSideCollapsed(_ collapsed: Bool) {
        super.setSideCollapsed(collapsed)
        scheduleInspectorHiding()
    }

    override func write(isSideCollapsed: Bool) {
        isPresented.wrappedValue = !isSideCollapsed
        scheduleInspectorHiding()
    }

    // A turn later: this changes preferences of a graph that can be updating now.
    private func scheduleInspectorHiding() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            panes[sideIndex].host.isHiddenForReuse = sideItem.isCollapsed
        }
    }
}
#endif
