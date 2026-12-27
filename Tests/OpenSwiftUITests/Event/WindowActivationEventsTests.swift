// Copyright (C) 2026 Darling contributors

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

@MainActor
@Suite(.serialized)
struct WindowActivationEventsTests {
    private var target: some View { Color.red.onTapGesture {} }

    @Test(arguments: [
        (nil, nil, nil), (nil, true, true), (nil, false, false),
        (true, nil, true), (true, true, true), (true, false, false),
        (false, nil, false), (false, true, false), (false, false, false),
    ] as [(Bool?, Bool?, Bool?)])
    func falseWinsOverTrue(outer: Bool?, inner: Bool?, result: Bool?) {
        #expect(combinedWindowActivationEvents(outer: outer, inner: inner) == result)
    }

    @Test
    func theViewUnderTheClickDecides() throws {
        try #expect(!acceptsFirstMouse(target))
        try #expect(acceptsFirstMouse(target.allowsWindowActivationEvents()))
        try #expect(!acceptsFirstMouse(target.allowsWindowActivationEvents(nil)))
        try #expect(!acceptsFirstMouse(target.allowsWindowActivationEvents().allowsWindowActivationEvents(false)))
        let columns = HStack(spacing: 0) {
            target
            target.allowsWindowActivationEvents()
        }
        try #expect(!acceptsFirstMouse(columns, x: 50))
        try #expect(acceptsFirstMouse(columns, x: 150))
    }

    @Test
    func aScrollViewPassesTheValueOn() throws {
        let content = ScrollView { target.frame(height: 300) }
        try #expect(acceptsFirstMouse(content.allowsWindowActivationEvents(true)))
        try #expect(!acceptsFirstMouse(content))
    }

    /// Whether the view that a click at `x` goes to takes the click that activates the window.
    private func acceptsFirstMouse(_ content: some View, x: CGFloat = 100) throws -> Bool {
        try Semantics.v6.test {
            _ = NSApplication.shared
            let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
            let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            defer { window.close() }
            let host = NSHostingView(rootView: content)
            host.sizingOptions = []
            host.frame = frame
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
            let event = try #require(NSEvent.mouseEvent(
                with: .leftMouseDown, location: CGPoint(x: x, y: 50), modifierFlags: [], timestamp: 1,
                windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1
            ))
            return try #require(host.hitTest(CGPoint(x: x, y: 50))).acceptsFirstMouse(for: event)
        }
    }
}
#endif
