//
//  AppKitAccessibilityActionTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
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

private let press = #selector(NSAccessibilityElement.accessibilityPerformPress)
private let menu = #selector(NSAccessibilityElement.accessibilityPerformShowMenu)
private let increment = #selector(NSAccessibilityElement.accessibilityPerformIncrement)

@MainActor
@Suite(.tags(.aigc))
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
        var focusSecond: (@escaping () -> Void) -> Void

        var body: some View {
            report(first, second)
            focusSecond { second = true }
            return VStack {
                Color.red.frame(width: 40, height: 20).accessibilityLabel("First").accessibilityFocused($first)
                Color.red.frame(width: 40, height: 20).accessibilityLabel("Second").accessibilityFocused($second)
            }
        }
    }

    @Test
    func theFocusOfTheAssistiveTechnologyReachesTheState() throws {
        var state: [Bool] = []
        let harness = Harness(TwoFields(report: { state = [$0, $1] }, focusSecond: { _ in }))
        defer { harness.close() }
        #expect(harness.elements.map { $0.accessibilityLabel() } == ["First", "Second"])
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [false, false])

        try #require(harness.elements.first).setAccessibilityFocused(true)
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [true, false])
        #expect(state == [true, false])

        // The states are separate, and only one view can have the focus.
        try #require(harness.elements.last).setAccessibilityFocused(true)
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [false, true])
        #expect(state == [false, true])

        try #require(harness.elements.last).setAccessibilityFocused(false)
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [false, false])
        #expect(state == [false, false])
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
    func oneStateNamesTheFocusedView() throws {
        var focus: String?
        let harness = Harness(Choice(report: { focus = $0 }))
        defer { harness.close() }
        #expect(harness.elements.count == 2)
        try #require(harness.elements.last).setAccessibilityFocused(true)
        #expect(harness.elements.count == 2)
        #expect(focus == "b")
        try #require(harness.elements.first).setAccessibilityFocused(true)
        #expect(harness.elements.map { $0.isAccessibilityFocused() } == [true, false])
        #expect(focus == "a")
    }
}
#endif
