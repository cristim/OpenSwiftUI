// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Foundation
import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
func descendants<View: NSView>(of type: View.Type, in view: NSView) -> [View] {
    ((view as? View).map { [$0] } ?? []) + view.subviews.flatMap { descendants(of: type, in: $0) }
}

@MainActor
struct SplitFixture<Content: View> {
    let window: NSWindow
    let host: NSHostingView<Content>

    init(rootView: Content, width: CGFloat = 800) {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: width, height: 400)
        window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        host = NSHostingView(rootView: rootView)
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
    }

    var splitView: NSSplitView? {
        descendants(of: NSSplitView.self, in: host).first
    }

    func settle(until condition: () -> Bool) {
        let end = Date().addingTimeInterval(3)
        repeat {
            host.layoutSubtreeIfNeeded()
            descendants(of: NSView.self, in: host).forEach { $0.layoutSubtreeIfNeeded() }
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        } while !condition() && Date() < end
    }

    // Suspends, so that work on the main queue runs.
    func settleMainQueue(until condition: () -> Bool) async throws {
        let end = Date().addingTimeInterval(3)
        repeat {
            host.layoutSubtreeIfNeeded()
            descendants(of: NSView.self, in: host).forEach { $0.layoutSubtreeIfNeeded() }
            try await Task.sleep(nanoseconds: 20_000_000)
        } while !condition() && Date() < end
    }
}

private final class Recorder {
    var sidebar = ""
    var detail = ""
    var parentBodies = 0
    var change: (() -> Void)?
}

private struct LabelKey: EnvironmentKey {
    static var defaultValue: String { "none" }
}

extension EnvironmentValues {
    fileprivate var splitLabel: String {
        get { self[LabelKey.self] }
        set { self[LabelKey.self] = newValue }
    }
}

private struct EnvironmentReader: View {
    @Environment(\.splitLabel) private var label
    let report: (String) -> Void

    var body: some View {
        report(label)
        return Color.red
    }
}

struct ValueReader: View {
    let value: String
    let report: (String) -> Void

    var body: some View {
        report(value)
        return Color.red
    }
}

@available(macOS 13.0, *)
private struct Columns: View {
    var name: String
    let recorder: Recorder

    var body: some View {
        NavigationSplitView {
            ValueReader(value: "sidebar \(name)") { recorder.sidebar = $0 }
        } detail: {
            ValueReader(value: "detail \(name)") { recorder.detail = $0 }
        }
    }
}

@available(macOS 13.0, *)
private struct EnvironmentColumns: View {
    let recorder: Recorder

    var body: some View {
        recorder.parentBodies += 1
        return NavigationSplitView {
            EnvironmentReader { recorder.sidebar = $0 }
        } detail: {
            EnvironmentReader { recorder.detail = $0 }
        }
    }
}

@available(macOS 13.0, *)
private struct EnvironmentSource: View {
    @State private var label = "initial"
    let recorder: Recorder

    var body: some View {
        EnvironmentColumns(recorder: recorder)
            .environment(\.splitLabel, label)
            .onAppear { recorder.change = { label = "changed" } }
    }
}

private struct Writer: View {
    @Binding var count: Int
    let recorder: Recorder

    var body: some View {
        Color.red.onAppear { recorder.change = { count += 1 } }
    }
}

private struct Reader: View {
    @Binding var count: Int
    let recorder: Recorder

    var body: some View {
        recorder.detail = "\(count)"
        return Color.blue
    }
}

@available(macOS 13.0, *)
private struct SharedState: View {
    @State private var count = 0
    let recorder: Recorder

    var body: some View {
        // The parent only passes the binding on.
        NavigationSplitView {
            Writer(count: $count, recorder: recorder)
        } detail: {
            Reader(count: $count, recorder: recorder)
        }
    }
}

@MainActor
private final class VisibilityStore {
    var value: NavigationSplitViewVisibility
    var writes: [NavigationSplitViewVisibility] = []

    init(_ value: NavigationSplitViewVisibility) {
        self.value = value
    }

    var binding: Binding<NavigationSplitViewVisibility> {
        Binding(get: { self.value }, set: { self.value = $0; self.writes.append($0) })
    }
}

@available(macOS 13.0, *)
private struct BoundColumns: View {
    var name = ""
    let store: VisibilityStore
    let recorder: Recorder

    var body: some View {
        NavigationSplitView(columnVisibility: store.binding) {
            Color.red
        } detail: {
            ValueReader(value: name) { recorder.detail = $0 }
        }
    }
}

private final class CollapseTrigger {
    var controller: NSSplitViewController?
}

private struct CollapseInUpdate: NSViewRepresentable {
    var count: Int
    let trigger: CollapseTrigger

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        trigger.controller?.splitViewItems[0].isCollapsed = true
        trigger.controller = nil
    }
}

// Has its own state, so that asking it does not update the split view.
private struct CollapseWhenAsked: View {
    @State private var count = 0
    let trigger: CollapseTrigger
    let recorder: Recorder

    var body: some View {
        CollapseInUpdate(count: count, trigger: trigger)
            .onAppear { recorder.change = { count += 1 } }
    }
}

@available(macOS 13.0, *)
private struct StateColumns: View {
    @State private var visibility = NavigationSplitViewVisibility.all
    let trigger: CollapseTrigger
    let recorder: Recorder

    var body: some View {
        recorder.detail = visibility == .detailOnly ? "detailOnly" : "all"
        return VStack {
            CollapseWhenAsked(trigger: trigger, recorder: recorder)
                .frame(height: 1)
            NavigationSplitView(columnVisibility: $visibility) {
                Color.red
            } detail: {
                Color.blue
            }
        }
    }
}

extension SplitFixture {
    var isSidebarCollapsed: Bool? {
        guard let splitView, let sidebar = splitView.arrangedSubviews.first else { return nil }
        return splitView.isSubviewCollapsed(sidebar)
    }
}

@available(macOS 13.0, *)
private struct WidthColumns: View {
    var ideal: CGFloat
    var fixed: CGFloat?
    var store: VisibilityStore?
    var minimum: CGFloat? = 150
    var maximum: CGFloat? = 300

    private var sidebar: some View {
        VStack {
            if let fixed {
                Color.red.navigationSplitViewColumnWidth(fixed)
            }
            Color.red.navigationSplitViewColumnWidth(min: minimum, ideal: ideal, max: maximum)
        }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: store?.binding ?? .constant(.all)) {
            sidebar
        } detail: {
            Color.blue.navigationSplitViewColumnWidth(min: 120, ideal: 400)
        }
    }
}

extension SplitFixture {
    var sidebarWidth: CGFloat? {
        splitView?.arrangedSubviews.first?.frame.width
    }

    func dragDivider(to position: CGFloat) throws {
        let splitView = try #require(splitView)
        let start = try #require(sidebarWidth)
        func event(_ type: NSEvent.EventType, x: CGFloat) throws -> NSEvent {
            let location = splitView.convert(NSPoint(x: x, y: splitView.bounds.midY), to: nil)
            let event: NSEvent? = NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1
            )
            return try #require(event)
        }
        // Queued first: the split view reads them while it handles the press.
        NSApp.postEvent(try event(.leftMouseDragged, x: position), atStart: false)
        NSApp.postEvent(try event(.leftMouseUp, x: position), atStart: false)
        splitView.mouseDown(with: try event(.leftMouseDown, x: start))
        settle { sidebarWidth == position }
    }
}

private let toggleSidebar = #selector(NSSplitViewController.toggleSidebar(_:))

final class KeyView: NSView {
    override var acceptsFirstResponder: Bool { true }
}

// Sends the action as a menu item without a target does.
@MainActor
func sendToggleSidebar(in window: NSWindow, from responder: NSView?) throws {
    try #require(window.makeFirstResponder(responder))
    let target = sequence(first: window.firstResponder ?? window, next: \.nextResponder).lazy.compactMap {
        $0.responds(to: toggleSidebar) ? $0 : $0.supplementalTarget(forAction: toggleSidebar, sender: nil)
    }.first
    try #require(target as? NSSplitViewController).toggleSidebar(nil)
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct NavigationSplitViewTests {
    @Test
    @available(macOS 13.0, *)
    func columnsFollowTheParent() throws {
        let recorder = Recorder()
        let fixture = SplitFixture(rootView: Columns(name: "first", recorder: recorder))
        defer { fixture.window.close() }

        fixture.settle { recorder.sidebar == "sidebar first" && recorder.detail == "detail first" }
        #expect(try #require(fixture.splitView).arrangedSubviews.count == 2)
        // With other sizing options a column's content would constrain the split view.
        for column in try #require(fixture.splitView).arrangedSubviews {
            #expect(descendants(of: NSHostingView<AnyView>.self, in: column).first?.sizingOptions == [])
        }

        fixture.host.rootView = Columns(name: "second", recorder: recorder)
        fixture.settle { recorder.sidebar == "sidebar second" && recorder.detail == "detail second" }
        #expect(recorder.sidebar == "sidebar second")
        #expect(recorder.detail == "detail second")
    }

    @Test
    @available(macOS 13.0, *)
    func environmentChangeAloneReachesTheColumns() throws {
        let recorder = Recorder()
        let fixture = SplitFixture(rootView: EnvironmentSource(recorder: recorder))
        defer { fixture.window.close() }

        fixture.settle { recorder.detail == "initial" && recorder.change != nil }
        let parentBodies = recorder.parentBodies
        try #require(recorder.change)()
        fixture.settle { recorder.sidebar == "changed" && recorder.detail == "changed" }
        #expect(recorder.sidebar == "changed")
        #expect(recorder.detail == "changed")
        #expect(recorder.parentBodies == parentBodies)
    }

    @Test
    @available(macOS 13.0, *)
    func columnsShareStateTheParentDoesNotRead() throws {
        let recorder = Recorder()
        let fixture = SplitFixture(rootView: SharedState(recorder: recorder))
        defer { fixture.window.close() }

        fixture.settle { recorder.detail == "0" && recorder.change != nil }
        try #require(recorder.change)()
        fixture.settle { recorder.detail == "1" }
        #expect(recorder.detail == "1")
    }

    @Test
    @available(macOS 13.0, *)
    func toolbarItemsOfBothColumnsReachTheWindow() async throws {
        let fixture = SplitFixture(rootView: NavigationSplitView {
            Color.red.toolbar { ToolbarItem { Color.blue.frame(width: 20, height: 20) } }
        } detail: {
            Color.red.toolbar { ToolbarItem { Color.blue.frame(width: 20, height: 20) } }
        })
        defer { fixture.window.close() }

        try await fixture.settleMainQueue { fixture.window.toolbar?.items.count == 2 }
        #expect(fixture.window.toolbar?.items.count == 2)
    }

    @Test
    @available(macOS 13.0, *)
    func unspecifiedProposalHasADefaultSize() throws {
        let fixture = SplitFixture(rootView: NavigationSplitView {
            Color.red
        } detail: {
            Color.blue
        }.fixedSize())
        defer { fixture.window.close() }

        fixture.settle { fixture.splitView?.frame.size == CGSize(width: 900, height: 450) }
        #expect(try #require(fixture.splitView).frame.size == CGSize(width: 900, height: 450))
    }

    @Test
    @available(macOS 13.0, *)
    func splitViewDoesNotLimitItsWindow() {
        let fixture = SplitFixture(rootView: NavigationSplitView {
            Color.red
        } detail: {
            Color.blue
        })
        defer { fixture.window.close() }

        fixture.settle { fixture.splitView != nil }
        fixture.host.sizingOptions = [.maxSize]
        fixture.host.updateConstraints()
        #expect(fixture.window.contentMaxSize.width > 900)
        #expect(fixture.window.contentMaxSize.height > 450)
    }

    @Test
    @available(macOS 13.0, *)
    func removedSplitViewReleasesItsColumns() {
        struct Removable: View {
            var shown: Bool

            var body: some View {
                if shown {
                    NavigationSplitView {
                        Color.red
                    } detail: {
                        Color.blue
                    }
                }
            }
        }
        let fixture = SplitFixture(rootView: Removable(shown: true))
        defer { fixture.window.close() }
        weak var column: NSView?
        autoreleasepool {
            fixture.settle { fixture.splitView != nil }
            column = fixture.splitView?.arrangedSubviews.first?.subviews.first
        }
        #expect(column != nil)

        fixture.host.rootView = Removable(shown: false)
        fixture.settle { column == nil }
        #expect(column == nil)
    }

    @Test
    @available(macOS 13.0, *)
    func styledViewKeepsItsContent() {
        let recorder = Recorder()
        let plain = Recorder()
        let fixture = SplitFixture(rootView: VStack {
            Columns(name: "balanced", recorder: recorder)
                .navigationSplitViewStyle(.balanced)
            ValueReader(value: "styled") { plain.sidebar = $0 }
                .navigationSplitViewStyle(.prominentDetail)
        })
        defer { fixture.window.close() }

        fixture.settle { recorder.detail == "detail balanced" && plain.sidebar == "styled" }
        #expect(recorder.detail == "detail balanced")
        #expect(plain.sidebar == "styled")
    }

    @Test
    @available(macOS 13.0, *)
    func visibilityValues() throws {
        let values: [NavigationSplitViewVisibility] = [.detailOnly, .doubleColumn, .all]
        for value in values {
            let data = try JSONEncoder().encode(value)
            #expect(try JSONDecoder().decode(NavigationSplitViewVisibility.self, from: data) == value)
        }
        #expect(values[0] != values[1] && values[1] != values[2] && values[0] != values[2])
        #expect(NavigationSplitViewVisibility.automatic == .all)
    }

    @Test(arguments: ["detailOnly", "doubleColumn", "all"])
    @available(macOS 13.0, *)
    func initialVisibility(name: String) async throws {
        let value: NavigationSplitViewVisibility = name == "detailOnly" ? .detailOnly : name == "all" ? .all : .doubleColumn
        let store = VisibilityStore(value)
        let fixture = SplitFixture(rootView: BoundColumns(store: store, recorder: Recorder()))
        defer { fixture.window.close() }

        try await fixture.settleMainQueue { fixture.isSidebarCollapsed != nil }
        #expect(fixture.isSidebarCollapsed == (name == "detailOnly"))
        #expect(store.writes.isEmpty)
    }

    @Test
    @available(macOS 13.0, *)
    func bindingChangesTheSidebarWithoutBeingWritten() async throws {
        let store = VisibilityStore(.all)
        let recorder = Recorder()
        let fixture = SplitFixture(rootView: BoundColumns(name: "a", store: store, recorder: recorder))
        defer { fixture.window.close() }
        try await fixture.settleMainQueue { recorder.detail == "a" }

        store.value = .detailOnly
        fixture.host.rootView = BoundColumns(name: "b", store: store, recorder: recorder)
        try await fixture.settleMainQueue { fixture.isSidebarCollapsed == true }
        #expect(fixture.isSidebarCollapsed == true)

        store.value = .doubleColumn
        fixture.host.rootView = BoundColumns(name: "c", store: store, recorder: recorder)
        try await fixture.settleMainQueue { fixture.isSidebarCollapsed == false && recorder.detail == "c" }
        #expect(fixture.isSidebarCollapsed == false)
        // Neither the changes nor an update that leaves the value alone writes it.
        fixture.host.rootView = BoundColumns(name: "d", store: store, recorder: recorder)
        try await fixture.settleMainQueue { recorder.detail == "d" }
        #expect(store.writes.isEmpty)
    }

    @Test
    @available(macOS 13.0, *)
    func collapsingTheSidebarWritesTheBinding() throws {
        let store = VisibilityStore(.doubleColumn)
        let fixture = SplitFixture(rootView: BoundColumns(store: store, recorder: Recorder()))
        defer { fixture.window.close() }
        fixture.settle { fixture.isSidebarCollapsed != nil }
        let controller = try #require(fixture.splitView?.delegate as? NSSplitViewController)

        controller.toggleSidebar(nil)
        fixture.settle { !store.writes.isEmpty }
        #expect(store.writes == [.detailOnly])

        controller.toggleSidebar(nil)
        fixture.settle { store.writes.count == 2 }
        #expect(store.writes == [.detailOnly, .all])
    }

    @Test
    @available(macOS 13.0, *)
    func updateWithoutABindingKeepsACollapsedSidebar() throws {
        let recorder = Recorder()
        let fixture = SplitFixture(rootView: Columns(name: "first", recorder: recorder))
        defer { fixture.window.close() }
        fixture.settle { recorder.detail == "detail first" }
        try #require(fixture.splitView?.delegate as? NSSplitViewController).toggleSidebar(nil)

        fixture.host.rootView = Columns(name: "second", recorder: recorder)
        fixture.settle { recorder.detail == "detail second" }
        #expect(fixture.isSidebarCollapsed == true)
    }

    @Test
    @available(macOS 13.0, *)
    func collapseDuringAnUpdateStillReachesTheBinding() async throws {
        let trigger = CollapseTrigger()
        let recorder = Recorder()
        let fixture = SplitFixture(rootView: StateColumns(trigger: trigger, recorder: recorder))
        defer { fixture.window.close() }
        try await fixture.settleMainQueue { fixture.isSidebarCollapsed != nil && recorder.change != nil }

        trigger.controller = try #require(fixture.splitView?.delegate as? NSSplitViewController)
        try #require(recorder.change)()
        try await fixture.settleMainQueue { recorder.detail == "detailOnly" }
        #expect(recorder.detail == "detailOnly")
    }

    @Test
    @available(macOS 13.0, *)
    func dismantledSplitViewStopsWritingTheBinding() throws {
        _ = NSApplication.shared
        let store = VisibilityStore(.all)
        let coordinator = AppKitSplitViewCoordinator()
        let view = coordinator.makeView(
            sidebar: AnyView(Color.red),
            detail: AnyView(Color.blue),
            isSidebarCollapsed: false
        )
        coordinator.update(visibility: store.binding, isBound: true)
        let splitView = try #require(descendants(of: NSSplitView.self, in: view).first)
        let controller = try #require(splitView.delegate as? NSSplitViewController)
        controller.splitViewItems[0].isCollapsed = true
        splitView.adjustSubviews()
        #expect(store.writes == [.detailOnly])

        AppKitNavigationSplitView<Color, Color>.dismantleNSView(view, coordinator: coordinator)
        controller.splitViewItems[0].isCollapsed = false
        splitView.adjustSubviews()
        #expect(store.writes == [.detailOnly])
    }

    @Test
    @available(macOS 13.0, *)
    func columnWidths() async throws {
        let fixture = SplitFixture(rootView: WidthColumns(ideal: 260))
        defer { fixture.window.close() }

        try await fixture.settleMainQueue { fixture.sidebarWidth == 260 }
        let splitView = try #require(fixture.splitView)
        let controller = try #require(splitView.delegate as? NSSplitViewController)
        #expect(splitView.isVertical && splitView.dividerStyle == .thin)
        #expect(fixture.sidebarWidth == 260)
        #expect(controller.splitViewItems[0].minimumThickness == 150)
        #expect(controller.splitViewItems[0].maximumThickness == 300)
        #expect(controller.splitViewItems[1].minimumThickness == 120)

        // The first request wins, and a single width fixes all three.
        fixture.host.rootView = WidthColumns(ideal: 280, fixed: 240)
        try await fixture.settleMainQueue { fixture.sidebarWidth == 240 }
        #expect(fixture.sidebarWidth == 240)
        #expect(controller.splitViewItems[0].minimumThickness == 240)
        #expect(controller.splitViewItems[0].maximumThickness == 240)
    }

    @Test
    @available(macOS 13.0, *)
    func draggedDividerSurvivesAnUpdate() async throws {
        let fixture = SplitFixture(rootView: WidthColumns(ideal: 260))
        defer { fixture.window.close() }
        try await fixture.settleMainQueue { fixture.sidebarWidth == 260 }

        try fixture.dragDivider(to: 180)
        #expect(fixture.sidebarWidth == 180)

        fixture.host.rootView = WidthColumns(ideal: 280)
        try await fixture.settleMainQueue { false }
        #expect(fixture.sidebarWidth == 180)
    }

    @Test
    @available(macOS 13.0, *)
    func hiddenSidebarGetsItsWidthWhenFirstShown() async throws {
        let store = VisibilityStore(.detailOnly)
        let fixture = SplitFixture(rootView: WidthColumns(ideal: 260, store: store))
        defer { fixture.window.close() }

        try await fixture.settleMainQueue { false }
        #expect(fixture.isSidebarCollapsed == true)
        #expect(store.writes.isEmpty)

        store.value = .all
        fixture.host.rootView = WidthColumns(ideal: 260, store: store)
        try await fixture.settleMainQueue { fixture.sidebarWidth == 260 }
        #expect(fixture.sidebarWidth == 260)
        #expect(store.writes.isEmpty)
    }

    @Test
    @available(macOS 13.0, *)
    func nestedSplitViewKeepsItsWidthsToItself() async throws {
        let fixture = SplitFixture(rootView: NavigationSplitView {
            Color.red
        } detail: {
            NavigationSplitView {
                Color.blue.navigationSplitViewColumnWidth(160)
            } detail: {
                Color.green.navigationSplitViewColumnWidth(min: 170, ideal: 180)
            }
        })
        defer { fixture.window.close() }

        try await fixture.settleMainQueue { false }
        let controller = try #require(fixture.splitView?.delegate as? NSSplitViewController)
        #expect(controller.splitViewItems[1].minimumThickness < 0)
        #expect(fixture.sidebarWidth == 200)
    }

    // Ideal, minimum, and the width and minimum that result.
    @Test(arguments: [[60, -1, 60, 60], [90, 200, 200, 200]] as [[CGFloat]])
    @available(macOS 13.0, *)
    func idealBelowTheMinimumKeepsTheSidebarShown(values: [CGFloat]) async throws {
        let store = VisibilityStore(.all)
        let minimum = values[1] < 0 ? nil : values[1]
        let fixture = SplitFixture(rootView: WidthColumns(
            ideal: values[0], store: store, minimum: minimum, maximum: .infinity
        ))
        defer { fixture.window.close() }

        try await fixture.settleMainQueue { fixture.sidebarWidth == values[2] }
        try await fixture.settleMainQueue { false }
        let controller = try #require(fixture.splitView?.delegate as? NSSplitViewController)
        #expect(fixture.sidebarWidth == values[2])
        #expect(fixture.isSidebarCollapsed == false)
        #expect(controller.splitViewItems[0].minimumThickness == values[3])
        #expect(controller.splitViewItems[0].maximumThickness == -1)
        #expect(store.writes.isEmpty)
    }

    @Test
    @available(macOS 13.0, *)
    func narrowSplitViewGetsTheIdealWidthWhenWidened() async throws {
        let store = VisibilityStore(.all)
        let fixture = SplitFixture(rootView: WidthColumns(ideal: 260, store: store), width: 300)
        defer { fixture.window.close() }
        try await fixture.settleMainQueue { fixture.sidebarWidth != nil }
        try await fixture.settleMainQueue { false }
        #expect(try #require(fixture.sidebarWidth) < 260)

        fixture.window.setContentSize(NSSize(width: 800, height: 400))
        try await fixture.settleMainQueue { fixture.sidebarWidth == 260 }
        #expect(fixture.sidebarWidth == 260)
        #expect(store.writes.isEmpty)
    }

    @Test
    @available(macOS 13.0, *)
    func resizeAfterTheIdealWidthLeavesTheDividerAlone() async throws {
        let store = VisibilityStore(.all)
        let fixture = SplitFixture(rootView: WidthColumns(ideal: 260, store: store))
        defer { fixture.window.close() }
        try await fixture.settleMainQueue { fixture.sidebarWidth == 260 }
        // Moved by the program, which does not count as a drag.
        try #require(fixture.splitView).setPosition(180, ofDividerAt: 0)
        try await fixture.settleMainQueue { fixture.sidebarWidth == 180 }

        fixture.window.setContentSize(NSSize(width: 900, height: 400))
        try await fixture.settleMainQueue { false }
        #expect(fixture.sidebarWidth == 180)
        #expect(store.writes.isEmpty)
    }

    @Test(arguments: ["column", "sibling"])
    @available(macOS 13.0, *)
    func toggleSidebarFromTheContentView(focus: String) throws {
        let store = VisibilityStore(.all)
        let fixture = SplitFixture(rootView: BoundColumns(store: store, recorder: Recorder()))
        defer { fixture.window.close() }
        fixture.settle { fixture.isSidebarCollapsed != nil }
        let detail = try #require(fixture.splitView?.arrangedSubviews.last?.subviews.first)
        let view = KeyView()
        (focus == "column" ? detail : fixture.host).addSubview(view)

        try sendToggleSidebar(in: fixture.window, from: view)
        fixture.settle { !store.writes.isEmpty }
        #expect(fixture.isSidebarCollapsed == true)
        #expect(store.writes == [.detailOnly])
    }

    private struct PlainWindowApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
        }
    }

    @Test
    @available(macOS 13.0, *)
    func toggleSidebarWithTheWindowAsFirstResponder() throws {
        _ = NSApplication.shared
        let graph = AppGraph(app: PlainWindowApp())
        graph.instantiate()
        let item = try #require(graph.rootSceneList?.items.first)
        let store = VisibilityStore(.all)
        let controller = WindowController(
            NSHostingController(
                rootView: BoundColumns(store: store, recorder: Recorder())
            ),
            item: item
        )
        let window = try #require(controller.window)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.setContentSize(NSSize(width: 800, height: 400))
        let end = Date().addingTimeInterval(3)
        while descendants(of: NSSplitView.self, in: controller.hostingVC.host).isEmpty && Date() < end {
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }

        try sendToggleSidebar(in: window, from: nil)
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        #expect(store.writes == [.detailOnly])
    }

    @Test
    @available(macOS 13.0, *)
    func onlyToggleSidebarAndOnlyTheContentViewFindTheSplitView() throws {
        let fixture = SplitFixture(rootView: BoundColumns(store: VisibilityStore(.all), recorder: Recorder()))
        defer { fixture.window.close() }
        fixture.settle { fixture.splitView != nil }
        let controller = try #require(fixture.splitView?.delegate as? NSSplitViewController)
        let host = fixture.host

        #expect(host.supplementalTarget(forAction: toggleSidebar, sender: nil) as? NSSplitViewController === controller)
        #expect(host.supplementalTarget(forAction: Selector(("otherAction:")), sender: nil) == nil)
        let container = NSView(frame: host.frame)
        fixture.window.contentView = container
        container.addSubview(host)
        #expect(host.supplementalTarget(forAction: toggleSidebar, sender: nil) == nil)
    }

    @Test
    func withoutASidebarThereIsNoTarget() {
        let fixture = SplitFixture(rootView: Color.red)
        defer { fixture.window.close() }
        fixture.settle { false }
        #expect(fixture.host.supplementalTarget(forAction: toggleSidebar, sender: nil) == nil)

        let controller = NSSplitViewController()
        let child = NSViewController()
        child.view = NSView()
        controller.addSplitViewItem(NSSplitViewItem(viewController: child))
        #expect(sidebarTarget(forAction: toggleSidebar, in: controller.view) == nil)
    }
}
#endif
