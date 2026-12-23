//
//  AppKitAccessibilityActionTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
private final class Harness {
    let window: NSWindow
    let host: NSView

    init<Content: View>(_ content: Content) {
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content)
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        self.host = host
        host.layoutSubtreeIfNeeded()
    }

    /// AppKit asks for the elements again on every query, so each read makes new ones.
    var elements: [NSAccessibilityElement] {
        host.layoutSubtreeIfNeeded()
        return (host.accessibilityChildren() ?? []).compactMap { $0 as? NSAccessibilityElement }
    }

    func close() { window.close() }
}

/// State changes and announcements are delivered by later turns of the main loop.
@MainActor
private func waitForAccessibilityFocus(_ harness: Harness, until condition: () -> Bool) async throws {
    let deadline = Date(timeIntervalSinceNow: 5)
    while !condition(), Date() < deadline {
        harness.host.layoutSubtreeIfNeeded()
        try await Task.sleep(nanoseconds: 10_000_000)
    }
    #expect(condition())
}

/// Records the labels of the elements that are announced as focused.
@MainActor
private final class FocusAnnouncements {
    var labels: [String] = []
    private let post = postAccessibilityFocusNotification

    init() {
        postAccessibilityFocusNotification = { [weak self] in self?.labels.append($0.accessibilityLabel() ?? "") }
    }

    func restore() { postAccessibilityFocusNotification = post }
}

private let press = #selector(NSAccessibilityElement.accessibilityPerformPress)
private let menu = #selector(NSAccessibilityElement.accessibilityPerformShowMenu)
private let increment = #selector(NSAccessibilityElement.accessibilityPerformIncrement)

@MainActor
@Suite(.serialized, .tags(.aigc))
struct AppKitAccessibilityActionTests {
    private var box: some View {
        Color.red.frame(width: 40, height: 20)
    }

    @Test
    func eachKindOfActionHasItsOwnWayIn() throws {
        var performed: [String] = []
        let harness = Harness(
            box.accessibilityAction { performed.append("press") }
                .accessibilityAction(.showMenu) { performed.append("menu") }
                .accessibilityAction(AccessibilityActionKind(named: Text(verbatim: "Reset"))) { performed.append("reset") }
        )
        defer { harness.close() }
        #expect(harness.elements.count == 1)
        let element = try #require(harness.elements.first)
        #expect(element.accessibilityPerformPress())
        #expect(element.accessibilityPerformShowMenu())
        let custom = try #require(element.accessibilityCustomActions())
        #expect(custom.map(\.name) == ["Reset"])
        _ = custom.first?.handler?()
        #expect(performed == ["press", "menu", "reset"])
    }

    @Test
    func anElementOffersOnlyTheActionsItHas() throws {
        let harness = Harness(box.accessibilityAction(.showMenu) {})
        defer { harness.close() }
        let element = try #require(harness.elements.first)
        #expect(element.isAccessibilitySelectorAllowed(menu))
        #expect(!element.isAccessibilitySelectorAllowed(press))
        #expect(!element.isAccessibilitySelectorAllowed(increment))
        #expect(!element.accessibilityPerformPress())
        #expect(!element.accessibilityPerformIncrement())
    }

    @Test
    func escapeAndDeleteReachTheirHandlers() throws {
        var performed: [String] = []
        let harness = Harness(
            box.accessibilityAction(.escape) { performed.append("escape") }
                .accessibilityAction(.delete) { performed.append("delete") }
        )
        defer { harness.close() }
        #expect(harness.elements.count == 1)
        let element = try #require(harness.elements.first)
        #expect(!element.isAccessibilitySelectorAllowed(press))
        let cancelled = element.accessibilityPerformCancel()
        let deleted = element.accessibilityPerformDelete()
        #expect(cancelled && deleted)
        #expect(performed == ["escape", "delete"])
    }

    @Test
    func namedActionsAreListedOuterFirstHoweverTheyAreAttached() throws {
        let first = String("First"), second = String("Second")
        // A String chains on the attachment of the previous modifier, a key makes its own.
        let chained = Harness(box.accessibilityLabel("Box").accessibilityAction(named: first) {}
            .accessibilityAction(named: second) {})
        defer { chained.close() }
        let separate = Harness(box.accessibilityAction(named: "First") {}.accessibilityAction(named: "Second") {})
        defer { separate.close() }
        for harness in [chained, separate] {
            let element = try #require(harness.elements.first)
            let actions = try #require(element.accessibilityCustomActions())
            #expect(actions.map(\.name) == ["Second", "First"])
        }
    }

    @Test
    func adjustingTellsTheDirection() throws {
        var directions: [AccessibilityAdjustmentDirection] = []
        let harness = Harness(
            box.accessibilityLabel("Volume").accessibilityAdjustableAction { directions.append($0) }
        )
        defer { harness.close() }
        #expect(harness.elements.count == 1)
        let element = try #require(harness.elements.first)
        #expect(element.accessibilityLabel() == "Volume")
        #expect(element.isAccessibilitySelectorAllowed(increment))
        #expect(element.accessibilityPerformIncrement())
        #expect(element.accessibilityPerformDecrement())
        #expect(directions == [.increment, .decrement])
    }

    private struct TwoFields: View {
        @AccessibilityFocusState var first: Bool
        @AccessibilityFocusState var second: Bool
        var report: (Bool, Bool) -> Void
        var focusFirst: (@escaping () -> Void) -> Void = { _ in }
        var focusSecond: (@escaping () -> Void) -> Void

        var body: some View {
            report(first, second)
            focusFirst { first = true }
            focusSecond { second = true }
            return VStack {
                Color.red.frame(width: 40, height: 20).accessibilityLabel("First").accessibilityFocused($first)
                Color.red.frame(width: 40, height: 20).accessibilityLabel("Second").accessibilityFocused($second)
            }
        }
    }

    @Test
    func theFocusOfTheAssistiveTechnologyReachesTheState() async throws {
        var state: [Bool] = []
        let harness = Harness(TwoFields(report: { state = [$0, $1] }, focusSecond: { _ in }))
        defer { harness.close() }
        #expect(harness.elements.map { $0.accessibilityLabel() } == ["First", "Second"])
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [false, false])

        try #require(harness.elements.first).setAccessibilityFocused(true)
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [true, false])
        try await waitForAccessibilityFocus(harness) { state == [true, false] }

        // The states are separate, and only one view can have the focus.
        try #require(harness.elements.last).setAccessibilityFocused(true)
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [false, true])
        try await waitForAccessibilityFocus(harness) { state == [false, true] }

        try #require(harness.elements.last).setAccessibilityFocused(false)
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [false, false])
        try await waitForAccessibilityFocus(harness) { state == [false, false] }
    }

    @Test
    func settingTheStateFocusesTheElement() throws {
        var focusSecond: () -> Void = {}
        let harness = Harness(TwoFields(report: { _, _ in }, focusSecond: { focusSecond = $0 }))
        defer { harness.close() }
        #expect(harness.elements.count == 2)
        focusSecond()
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [false, true])
    }

    private struct Choice: View {
        @AccessibilityFocusState var focus: String?
        var report: (String?) -> Void

        var body: some View {
            report(focus)
            return VStack {
                ForEach(["a", "b"], id: \.self) { name in
                    Color.red.frame(width: 40, height: 20).accessibilityFocused($focus, equals: name)
                }
            }
        }
    }

    @Test
    func oneStateNamesTheFocusedView() async throws {
        var focus: String?
        let harness = Harness(Choice(report: { focus = $0 }))
        defer { harness.close() }
        #expect(harness.elements.count == 2)
        try #require(harness.elements.last).setAccessibilityFocused(true)
        #expect(harness.elements.count == 2)
        try await waitForAccessibilityFocus(harness) { focus == "b" }
        try #require(harness.elements.first).setAccessibilityFocused(true)
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [true, false])
        try await waitForAccessibilityFocus(harness) { focus == "a" }
    }

    private struct Removable: View {
        @AccessibilityFocusState var focus: Bool
        @State var shown = false
        var controls: (_ read: @escaping () -> Bool, _ set: @escaping (Bool, Bool) -> Void) -> Void

        var body: some View {
            controls({ focus }, { focus = $0; shown = $1 })
            return VStack {
                if shown {
                    Color.red.frame(width: 40, height: 20).accessibilityLabel("Late").accessibilityFocused($focus)
                }
            }
        }
    }

    @Test
    func aViewInsertedWithTheRequestIsFocusedAndRemovingItResetsTheState() async throws {
        let announcements = FocusAnnouncements()
        defer { announcements.restore() }
        var read: () -> Bool = { false }
        var set: (Bool, Bool) -> Void = { _, _ in }
        let harness = Harness(Removable(controls: { read = $0; set = $1 }))
        defer { harness.close() }
        #expect(harness.elements.isEmpty)

        set(true, true)
        try await waitForAccessibilityFocus(harness) { announcements.labels.contains("Late") }
        #expect(read())

        set(true, false)
        try await waitForAccessibilityFocus(harness) { !read() }
    }

    @Test
    func aSecondStateSetInCodeClearsTheFirst() async throws {
        let announcements = FocusAnnouncements()
        defer { announcements.restore() }
        var state: [Bool] = []
        var focusFirst: () -> Void = {}
        var focusSecond: () -> Void = {}
        let harness = Harness(TwoFields(
            report: { state = [$0, $1] },
            focusFirst: { focusFirst = $0 },
            focusSecond: { focusSecond = $0 }
        ))
        defer { harness.close() }

        focusFirst()
        try await waitForAccessibilityFocus(harness) { announcements.labels.last == "First" }
        focusSecond()
        try await waitForAccessibilityFocus(harness) {
            announcements.labels.last == "Second" && state == [false, true]
        }
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [false, true])
    }

    private struct TwoHosts: View {
        @AccessibilityFocusState var outer: Bool
        @AccessibilityFocusState var inner: Bool
        var controls: (_ read: @escaping () -> [Bool], _ focusInner: @escaping () -> Void) -> Void

        var body: some View {
            controls({ [outer, inner] }, { inner = true })
            return VStack {
                Color.red.frame(width: 40, height: 20)
                    .accessibilityLabel("Outer").accessibilityFocused($outer)
                ScrollView {
                    Color.red.frame(width: 40, height: 20)
                        .accessibilityLabel("Inner").accessibilityFocused($inner)
                }
            }
        }
    }

    @Test
    func theFocusMovesBetweenHostingViews() async throws {
        let announcements = FocusAnnouncements()
        defer { announcements.restore() }
        var read: () -> [Bool] = { [] }
        var focusInner: () -> Void = {}
        let harness = Harness(TwoHosts(controls: { read = $0; focusInner = $1 }))
        defer { harness.close() }

        func element(_ label: String, in view: NSView) -> NSAccessibilityElement? {
            let own = (view.accessibilityChildren() ?? []).lazy.compactMap { $0 as? NSAccessibilityElement }
            return own.first { $0.accessibilityLabel() == label }
                ?? view.subviews.lazy.compactMap { element(label, in: $0) }.first
        }
        try await waitForAccessibilityFocus(harness) { element("Inner", in: harness.host) != nil }

        focusInner()
        try await waitForAccessibilityFocus(harness) { announcements.labels.last == "Inner" }
        try #require(element("Outer", in: harness.host)).setAccessibilityFocused(true)
        #expect(read() == [true, false])
        try #require(element("Inner", in: harness.host)).setAccessibilityFocused(true)
        #expect(read() == [false, true])
    }

    private struct Swapped: View {
        @AccessibilityFocusState var focus: Bool
        @State var isSwapped = false
        var controls: (_ read: @escaping () -> Bool, _ set: @escaping (Bool) -> Void) -> Void

        var body: some View {
            controls({ focus }, { focus = true; isSwapped = $0 })
            return VStack {
                if isSwapped {
                    Color.blue.frame(width: 40, height: 20).accessibilityLabel("After").accessibilityFocused($focus)
                } else {
                    Color.red.frame(width: 40, height: 20).accessibilityLabel("Before").accessibilityFocused($focus)
                }
            }
        }
    }

    @Test
    func aViewThatReplacesTheFocusedOneKeepsTheState() async throws {
        let announcements = FocusAnnouncements()
        defer { announcements.restore() }
        var read: () -> Bool = { false }
        var set: (Bool) -> Void = { _ in }
        let harness = Harness(Swapped(controls: { read = $0; set = $1 }))
        defer { harness.close() }

        set(false)
        try await waitForAccessibilityFocus(harness) { announcements.labels.last == "Before" }
        set(true)
        try await waitForAccessibilityFocus(harness) { announcements.labels.last == "After" }
        // The reset of the old view comes a turn later, and must not happen at all.
        try await Task.sleep(nanoseconds: 100_000_000)
        #expect(read())
    }
}
#endif
