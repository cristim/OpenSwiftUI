// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
private final class PresentationStore {
    var value: Bool
    var writes: [Bool] = []

    init(_ value: Bool) {
        self.value = value
    }

    var binding: Binding<Bool> {
        Binding(get: { self.value }, set: { self.value = $0; self.writes.append($0) })
    }
}

@available(macOS 14.0, *)
private struct Inspected: View {
    var name = ""
    let store: PresentationStore
    var report: (String) -> Void = { _ in }

    var body: some View {
        ValueReader(value: name, report: report)
            .inspector(isPresented: store.binding) {
                Color.blue.toolbar { ToolbarItem { Color.green.frame(width: 20, height: 20) } }
            }
    }
}

@available(macOS 14.0, *)
private struct WidthInspected: View {
    let store: PresentationStore

    var body: some View {
        Color.red.inspector(isPresented: store.binding) {
            Color.blue.inspectorColumnWidth(min: 200, ideal: 320, max: 400)
        }
    }
}

extension SplitFixture {
    fileprivate var isInspectorCollapsed: Bool? {
        guard let splitView, let inspector = splitView.arrangedSubviews.last else { return nil }
        return splitView.isSubviewCollapsed(inspector)
    }

    fileprivate var inspectorWidth: CGFloat? {
        splitView?.arrangedSubviews.last?.frame.width
    }

    fileprivate var toolbarItemCount: Int {
        window.toolbar?.items.count ?? 0
    }
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct InspectorTests {
    @Test
    @available(macOS 14.0, *)
    func startsClosedAndFollowsTheBinding() {
        let store = PresentationStore(false)
        var content = ""
        func view(_ name: String) -> Inspected {
            Inspected(name: name, store: store) { content = $0 }
        }
        let fixture = SplitFixture(rootView: view("a"))
        defer { fixture.window.close() }
        fixture.settle { content == "a" && fixture.isInspectorCollapsed != nil }
        #expect(fixture.isInspectorCollapsed == true)

        store.value = true
        fixture.host.rootView = view("b")
        fixture.settle { fixture.inspectorWidth == 270 && fixture.isInspectorCollapsed == false }
        #expect(fixture.isInspectorCollapsed == false)
        #expect(fixture.inspectorWidth == 270)

        store.value = false
        fixture.host.rootView = view("c")
        fixture.settle { fixture.isInspectorCollapsed == true && content == "c" }
        #expect(fixture.isInspectorCollapsed == true)
        #expect(store.writes.isEmpty)
    }

    @Test
    @available(macOS 14.0, *)
    func draggingTheInspectorClosedWritesFalse() throws {
        let store = PresentationStore(true)
        let fixture = SplitFixture(rootView: Inspected(store: store))
        defer { fixture.window.close() }
        fixture.settle { fixture.inspectorWidth == 270 }
        #expect(store.writes.isEmpty)

        try fixture.dragDivider(to: 795)
        fixture.settle { !store.writes.isEmpty }
        #expect(fixture.isInspectorCollapsed == true)
        #expect(store.writes == [false])
    }

    @Test
    @available(macOS 14.0, *)
    func closedInspectorHasNoToolbarItems() throws {
        let store = PresentationStore(false)
        let fixture = SplitFixture(rootView: Inspected(name: "a", store: store))
        defer { fixture.window.close() }
        fixture.settle { false }
        #expect(fixture.toolbarItemCount == 0)

        store.value = true
        fixture.host.rootView = Inspected(name: "b", store: store)
        fixture.settle { fixture.toolbarItemCount == 1 }
        #expect(fixture.toolbarItemCount == 1)

        try fixture.dragDivider(to: 795)
        fixture.settle { fixture.toolbarItemCount == 0 }
        #expect(fixture.toolbarItemCount == 0)

        store.value = true
        fixture.host.rootView = Inspected(name: "c", store: store)
        fixture.settle { fixture.toolbarItemCount == 1 }
        #expect(fixture.toolbarItemCount == 1)

        store.value = false
        fixture.host.rootView = Inspected(name: "d", store: store)
        fixture.settle { fixture.toolbarItemCount == 0 }
        #expect(fixture.toolbarItemCount == 0)
    }

    @Test
    @available(macOS 14.0, *)
    func widthAppliesAtFirstOpen() throws {
        let store = PresentationStore(false)
        let fixture = SplitFixture(rootView: WidthInspected(store: store))
        defer { fixture.window.close() }
        fixture.settle { fixture.isInspectorCollapsed != nil }

        store.value = true
        fixture.host.rootView = WidthInspected(store: store)
        fixture.settle { fixture.inspectorWidth == 320 }
        #expect(fixture.inspectorWidth == 320)
        let controller = try #require(fixture.splitView?.delegate as? NSSplitViewController)
        #expect(controller.splitViewItems[1].minimumThickness == 200)
        #expect(controller.splitViewItems[1].maximumThickness == 400)
        #expect(store.writes.isEmpty)
    }

    @Test(arguments: ["inspector", "splitView"])
    @available(macOS 14.0, *)
    func nestedWidthDoesNotSizeTheOuterInspector(container: String) throws {
        let fixture = SplitFixture(rootView: Color.red.inspector(isPresented: .constant(true)) {
            if container == "inspector" {
                Color.blue.inspector(isPresented: .constant(true)) {
                    Color.green.inspectorColumnWidth(min: 100, ideal: 120)
                }
            } else {
                NavigationSplitView {
                    Color.blue.inspectorColumnWidth(min: 100, ideal: 120)
                } detail: {
                    Color.green
                }
            }
        })
        defer { fixture.window.close() }

        fixture.settle { false }
        let controller = try #require(fixture.splitView?.delegate as? NSSplitViewController)
        #expect(controller.splitViewItems[1].minimumThickness == 270)
        #expect(fixture.inspectorWidth == 270)
    }

    @Test
    @available(macOS 14.0, *)
    func closedInspectorStartsHiddenForReuse() {
        _ = NSApplication.shared
        let coordinator = AppKitInspectorCoordinator()
        _ = coordinator.makeView(content: AnyView(Color.red), inspector: AnyView(Color.blue), isPresented: false)
        // Before any run loop turn, so that its preferences never reach the window.
        #expect(coordinator.panes[1].host.isHiddenForReuse)
    }

    @Test(arguments: ["inside", "around"])
    @available(macOS 14.0, *)
    func toggleSidebarFromTheInspector(nesting: String) throws {
        let columns = NavigationSplitView {
            Color.red
        } detail: {
            if nesting == "inside" {
                Color.blue.inspector(isPresented: .constant(true)) { Color.green }
            } else {
                Color.blue
            }
        }
        let fixture = SplitFixture(rootView: Group {
            if nesting == "inside" {
                columns
            } else {
                columns.inspector(isPresented: .constant(true)) { Color.green }
            }
        })
        defer { fixture.window.close() }
        fixture.settle { descendants(of: NSSplitView.self, in: fixture.host).count == 2 }

        let items = descendants(of: NSSplitView.self, in: fixture.host)
            .compactMap { $0.delegate as? NSSplitViewController }
            .flatMap(\.splitViewItems)
        let sidebar = try #require(items.first { $0.behavior == .sidebar })
        let inspector = try #require(items.first { $0.behavior == .inspector })
        let view = KeyView()
        inspector.viewController.view.addSubview(view)

        try sendToggleSidebar(in: fixture.window, from: view)
        #expect(sidebar.isCollapsed)
        #expect(!inspector.isCollapsed)
    }
}
#endif
