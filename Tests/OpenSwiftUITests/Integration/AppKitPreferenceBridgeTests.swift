//
//  AppKitPreferenceBridgeTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

private struct NameKey: PreferenceKey {
    static var defaultValue: String { "" }

    static func reduce(value: inout String, nextValue: () -> String) {
        value += nextValue()
    }
}

private struct CountKey: PreferenceKey {
    static var defaultValue: Int { 0 }

    static func reduce(value: inout Int, nextValue: () -> Int) {
        value += nextValue()
    }
}

private struct FirstNameKey: PreferenceKey {
    static var defaultValue: String { "" }

    static func reduce(value: inout String, nextValue: () -> String) {}
}

enum BridgeAnchorPresentation: CaseIterable {
    case sheet
    case alert
    case popover
    case focusable
}

extension View {
    @ViewBuilder
    fileprivate func presenting(_ presentation: BridgeAnchorPresentation) -> some View {
        switch presentation {
        case .sheet:
            sheet(isPresented: .constant(false)) { Color.red }
        case .alert:
            alert(isPresented: .constant(false)) { Alert(title: Text("Title")) }
        case .popover:
            popover(isPresented: .constant(false)) { Color.red }
        case .focusable:
            focusable()
        }
    }
}

private final class Recorder {
    var name = ""
    var count = 0
}

private struct Probe: View {
    var showsScrollView = true
    var name: String
    var count: Int
    let recorder: Recorder

    var body: some View {
        VStack {
            if showsScrollView {
                ScrollView {
                    Color.red.frame(width: 20, height: 20)
                        .preference(key: NameKey.self, value: name)
                        .preference(key: CountKey.self, value: count)
                }
            }
            Color.blue.frame(width: 20, height: 20)
        }
        .onPreferenceChange(NameKey.self) { recorder.name = $0 }
        .onPreferenceChange(CountKey.self) { recorder.count = $0 }
    }
}

@available(macOS 11.0, *)
private struct ToolbarProbe: View {
    var showsScrollView: Bool

    var body: some View {
        VStack {
            if showsScrollView {
                ScrollView {
                    Color.red.frame(width: 20, height: 20)
                        .toolbar {
                            ToolbarItem { Color.blue.frame(width: 20, height: 20) }
                        }
                }
            }
            Color.blue.frame(width: 20, height: 20)
        }
    }
}

private final class Trigger {
    var change: (() -> Void)?
}

private struct ChildStateRow: View {
    @State private var name = "initial"
    let trigger: Trigger

    var body: some View {
        Color.red.frame(width: 20, height: 20)
            .preference(key: NameKey.self, value: name)
            .onAppear { trigger.change = { name = "changed" } }
    }
}

@MainActor
private func scrollViews(in view: NSView) -> [NSScrollView] {
    ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap { scrollViews(in: $0) }
}

@MainActor
private func nestedHost(in view: NSView) -> NSView? {
    scrollViews(in: view).first?.contentView.subviews.first?.subviews.first
}

@MainActor
private func elementCount(in view: NSView, where matches: (NSAccessibilityElement) -> Bool) -> Int {
    (view.accessibilityChildren() ?? [])
        .compactMap { $0 as? NSAccessibilityElement }
        .filter(matches)
        .count
}

@MainActor
private func layoutTree(_ view: NSView) {
    view.layoutSubtreeIfNeeded()
    view.subviews.forEach { layoutTree($0) }
}

@MainActor
private struct Fixture<Content: View> {
    let window: NSWindow
    let host: NSHostingView<Content>

    init(rootView: Content) {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 200, height: 160)
        window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        host = NSHostingView(rootView: rootView)
        host.frame = frame
        window.contentView = host
    }

    func settle(until condition: () -> Bool) {
        let end = Date().addingTimeInterval(3)
        repeat {
            layoutTree(host)
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        } while !condition() && Date() < end
    }
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct AppKitPreferenceBridgeTests {
    @Test
    func nestedHostPreferencesFollowContentAndRemoval() {
        let recorder = Recorder()
        let fixture = Fixture(rootView: Probe(name: "first", count: 1, recorder: recorder))
        defer { fixture.window.close() }

        fixture.settle { recorder.name == "first" && recorder.count == 1 }
        #expect(recorder.name == "first")
        #expect(recorder.count == 1)

        fixture.host.rootView = Probe(name: "second", count: 2, recorder: recorder)
        fixture.settle { recorder.name == "second" && recorder.count == 2 }
        #expect(recorder.name == "second")
        #expect(recorder.count == 2)

        fixture.host.rootView = Probe(showsScrollView: false, name: "second", count: 2, recorder: recorder)
        fixture.settle { recorder.name == "" && recorder.count == 0 }
        #expect(recorder.name == "")
        #expect(recorder.count == 0)
    }

    @Test
    func childStateChangeUpdatesOuterPreference() throws {
        final class Received {
            var names: [String] = []
        }
        let received = Received()
        let trigger = Trigger()
        let fixture = Fixture(rootView: ScrollView { ChildStateRow(trigger: trigger) }
            .onPreferenceChange(NameKey.self) { received.names.append($0) })
        defer { fixture.window.close() }

        fixture.settle { received.names.last == "initial" && trigger.change != nil }
        try #require(received.names.last == "initial")
        let change = try #require(trigger.change)
        change()
        fixture.settle { received.names.last == "changed" }
        #expect(received.names.last == "changed")
    }

    @Test
    func siblingNestedHostsBothReachTheOuterHost() {
        let recorder = Recorder()
        let fixture = Fixture(rootView: VStack {
            ScrollView {
                Color.red.frame(width: 20, height: 20).preference(key: NameKey.self, value: "a")
            }
            ScrollView {
                Color.blue.frame(width: 20, height: 20).preference(key: NameKey.self, value: "b")
            }
        }
        .onPreferenceChange(NameKey.self) { recorder.name = $0 })
        defer { fixture.window.close() }

        fixture.settle { recorder.name == "ab" }
        #expect(recorder.name == "ab")
    }

    @Test
    func removingNestedHostRunsOnDisappearOnce() {
        final class Counter {
            var appeared = 0
            var disappeared = 0
        }
        struct Content: View {
            var showsScrollView: Bool
            let counter: Counter

            var body: some View {
                VStack {
                    if showsScrollView {
                        ScrollView {
                            Color.red.frame(width: 20, height: 20)
                                .onAppear { counter.appeared += 1 }
                                .onDisappear { counter.disappeared += 1 }
                        }
                    }
                    Color.blue.frame(width: 20, height: 20)
                }
            }
        }
        let counter = Counter()
        let fixture = Fixture(rootView: Content(showsScrollView: true, counter: counter))
        defer { fixture.window.close() }
        fixture.settle { counter.appeared == 1 }

        fixture.host.rootView = Content(showsScrollView: false, counter: counter)
        fixture.settle { counter.disappeared > 0 }
        // Let a late release of the nested host run before counting.
        fixture.settle { false }
        #expect(counter.disappeared == 1)
    }

    @Test
    func rowsOfNestedHostInBackgroundDoNotOverlap() throws {
        let fixture = Fixture(rootView: Color.clear.frame(width: 100, height: 100).background(
            ScrollView {
                Color.red.frame(width: 20, height: 80)
                Color.blue.frame(width: 20, height: 80)
            }
        ))
        defer { fixture.window.close() }

        fixture.settle { nestedHost(in: fixture.host)?.frame.height ?? 0 >= 160 }
        let nested = try #require(nestedHost(in: fixture.host))
        #expect(nested.frame.height >= 160)
    }

    @Test
    @available(macOS 11.0, *)
    func nestedAccessibilityElementsAreNotDuplicated() throws {
        let label = "nested label"
        let fixture = Fixture(rootView: ScrollView {
            Color.red.frame(width: 20, height: 20).accessibilityIdentifier("nested")
            Color.blue.frame(width: 20, height: 20)
                .accessibilityLabel("placeholder")
                .accessibilityLabel(label)
        })
        defer { fixture.window.close() }
        let identified = { (element: NSAccessibilityElement) in element.accessibilityIdentifier() == "nested" }
        let labeled = { (element: NSAccessibilityElement) in element.accessibilityLabel() == label }

        fixture.settle {
            nestedHost(in: fixture.host).map {
                elementCount(in: $0, where: identified) == 1 && elementCount(in: $0, where: labeled) == 1
            } == true
        }
        let nested = try #require(nestedHost(in: fixture.host))
        #expect(elementCount(in: nested, where: identified) == 1)
        #expect(elementCount(in: nested, where: labeled) == 1)
        #expect(elementCount(in: fixture.host, where: identified) == 0)
        #expect(elementCount(in: fixture.host, where: labeled) == 0)
    }

    @Test(arguments: BridgeAnchorPresentation.allCases)
    func presentationAnchorKeepsTheContentPreference(presentation: BridgeAnchorPresentation) {
        final class Received {
            var name = ""
        }
        let received = Received()
        let fixture = Fixture(rootView: Color.red.frame(width: 20, height: 20)
            .preference(key: FirstNameKey.self, value: "content")
            .presenting(presentation)
            .onPreferenceChange(FirstNameKey.self) { received.name = $0 })
        defer { fixture.window.close() }

        fixture.settle { received.name == "content" }
        #expect(received.name == "content")
    }

    @Test
    @available(macOS 11.0, *)
    func nestedHostToolbarReachesTheWindow() {
        let fixture = Fixture(rootView: ToolbarProbe(showsScrollView: true))
        defer { fixture.window.close() }

        fixture.settle { fixture.window.toolbar != nil }
        #expect(fixture.window.toolbar != nil)

        fixture.host.rootView = ToolbarProbe(showsScrollView: false)
        fixture.settle { fixture.window.toolbar == nil }
        #expect(fixture.window.toolbar == nil)
    }
}
#endif
