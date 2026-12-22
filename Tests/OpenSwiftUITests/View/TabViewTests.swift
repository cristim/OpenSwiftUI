//
//  TabViewTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

private struct ShownKey: PreferenceKey {
    static var defaultValue: String { "" }

    static func reduce(value: inout String, nextValue: () -> String) {
        value += nextValue()
    }
}

private final class Recorder {
    var shown = ""
}

// Both ForEach give their children the same IDs.
private struct RepeatedIDs: View {
    let recorder: Recorder

    var body: some View {
        TabView {
            ForEach(0 ..< 2) { Color.red.preference(key: ShownKey.self, value: "a\($0)") }
            ForEach(0 ..< 2) { Color.blue.preference(key: ShownKey.self, value: "b\($0)") }
        }
        .onPreferenceChange(ShownKey.self) { recorder.shown = $0 }
    }
}

@MainActor
private func tabView(in view: NSView) -> NSTabView? {
    view as? NSTabView ?? view.subviews.lazy.compactMap { tabView(in: $0) }.first
}

@MainActor
@Suite(.tags(.aigc))
struct TabViewTests {
    private let coordinator = AppKitTabViewCoordinator()

    private func show(_ names: [String]) {
        coordinator.update(
            tabs: names.map { (id: AnyHashable($0), content: AnyView(Text($0))) },
            titles: [AnyHashable("a"): "First"],
            environment: EnvironmentValues(),
            transaction: Transaction()
        )
    }

    private var hidden: [Bool] {
        coordinator.tabView.tabViewItems.map { ($0.view as? NSHostingView<AnyView>)?.isHiddenForReuse == true }
    }

    private var selectedIndex: Int? {
        coordinator.tabView.selectedTabViewItem.map { coordinator.tabView.indexOfTabViewItem($0) }
    }

    @Test
    func onlyTheSelectedTabIsShown() {
        _ = coordinator.makeView()
        show(["a", "b"])
        #expect(hidden == [false, true])
        coordinator.tabView.selectTabViewItem(at: 1)
        #expect(hidden == [true, false])
    }

    /// The titles a tab view's label reader reports for a label.
    private func titles(of label: some View) -> [AnyHashable: String] {
        let host = NSHostingView(
            rootView: Color.clear.modifier(TabTitleReader(id: AnyHashable("a"), label: AnyView(label)))
        )
        host.viewGraph.addPreference(TabTitlesKey.self)
        return Update.ensure {
            host.updateGraph()
            return host.viewGraph.preferenceValue(TabTitlesKey.self)
        }
    }

    @Test
    func theReaderGivesTheLabelsText() {
        #expect(titles(of: Text("Fonts")) == [AnyHashable("a"): "Fonts"])
        #expect(titles(of: Label("Fonts", systemImage: "folder")) == [AnyHashable("a"): "Fonts"])
    }

    @Test
    func itemsShowTheirTitles() {
        _ = coordinator.makeView()
        show(["a", "b"])
        #expect(coordinator.tabView.tabViewItems.map(\.label) == ["First", ""])
    }

    // AppKit selects the neighbor while removing, which must not be taken for the user's choice.
    @Test
    func removingTheSelectedTabSelectsTheFirst() {
        _ = coordinator.makeView()
        show(["a", "b", "c"])
        coordinator.tabView.selectTabViewItem(at: 2)
        show(["a", "b"])
        #expect(selectedIndex == 0)
        #expect(hidden == [false, true])
    }

    @Test
    func theSelectionFollowsItsTabWhenTabsMove() {
        _ = coordinator.makeView()
        show(["a", "b"])
        coordinator.tabView.selectTabViewItem(at: 1)
        show(["new", "a", "b"])
        #expect(selectedIndex == 2)
        #expect(hidden == [true, true, false])
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func childrenWithEqualIDsHaveTheirOwnTabs() throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let recorder = Recorder()
        let host = NSHostingView(rootView: RepeatedIDs(recorder: recorder))
        host.frame = frame
        window.contentView = host
        func settle(until condition: () -> Bool) {
            let end = Date().addingTimeInterval(3)
            repeat {
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.02))
            } while !condition() && Date() < end
        }
        settle { recorder.shown == "a0" }
        let found = try #require(tabView(in: host))
        #expect(found.numberOfTabViewItems == 4)
        found.selectTabViewItem(at: 2)
        settle { recorder.shown == "b0" }
        #expect(recorder.shown == "b0")
    }
}
#endif
