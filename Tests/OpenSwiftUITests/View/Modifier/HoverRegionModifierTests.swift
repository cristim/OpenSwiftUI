// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
struct HoverRegionModifierTests {
    private final class Log {
        var values: [String] = []
    }

    private struct Named: View {
        var name: String
        var log: Log

        var body: some View {
            Color.red.onHover { log.values.append("\(name) \($0)") }
        }
    }

    private struct Pair: View {
        var log: Log

        var body: some View {
            VStack {
                Group {
                    Color.red
                    Color.blue
                }
                .onHover { log.values.append("\($0)") }
            }
        }
    }

    private struct Removable: View {
        var isShown: Bool

        var body: some View {
            if isShown {
                Color.red.onHover { _ in }
            }
        }
    }

    private func trackers(in view: NSView) -> [NSView] {
        let own = view.trackingAreas.contains { ($0.owner as? NSView) === view && $0.options.contains(.inVisibleRect) }
        return (own ? [view] : []) + view.subviews.flatMap { trackers(in: $0) }
    }

    private func settle(_ host: NSView, until condition: () -> Bool) {
        let end = Date().addingTimeInterval(3)
        while !condition() && Date() < end {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }
    }

    private func withHost<Content: View>(_ content: Content, _ body: (NSHostingView<Content>) throws -> Void) rethrows {
        let frame = CGRect(x: 0, y: 0, width: 120, height: 80)
        let host = NSHostingView(rootView: content)
        host.frame = frame
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        try body(host)
    }

    private func event(_ type: NSEvent.EventType) throws -> NSEvent {
        try #require(NSEvent.enterExitEvent(
            with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, trackingNumber: 0, userData: nil
        ))
    }

    /// Apps built for macOS store one closure in this type without calling OpenSwiftUI.
    @Test
    func layoutIsOneClosure() {
        #expect(MemoryLayout<_HoverRegionModifier>.size == MemoryLayout<(Bool) -> Void>.size)
        #expect(MemoryLayout<_HoverRegionModifier>.alignment == MemoryLayout<(Bool) -> Void>.alignment)
    }

    @Test
    func onHoverReturnsTheHoverRegion() {
        let view: Any = Color.red.onHover { _ in }
        #expect(view is ModifiedContent<Color, _HoverRegionModifier>)
    }

    @Test
    func helpDoesNotUseTheHoverRegion() {
        let views: [Any] = [Color.red.help(Text("a")), Color.red.help("a"), Color.red.help(String("a"))]
        #expect(!views.contains { $0 is ModifiedContent<Color, _HoverRegionModifier> })
    }

    @Test
    func reportsEnterAndExit() throws {
        let log = Log()
        try withHost(Named(name: "a", log: log)) { host in
            settle(host) { trackers(in: host).count == 1 }
            let view = try #require(trackers(in: host).first)
            view.mouseEntered(with: try event(.mouseEntered))
            view.mouseExited(with: try event(.mouseExited))
            #expect(log.values == ["a true", "a false"])
            #expect(view.bounds.size == host.bounds.size)
            #expect(view.hitTest(.zero) == nil)
        }
    }

    @Test
    func usesTheLatestAction() throws {
        let log = Log()
        try withHost(Named(name: "old", log: log)) { host in
            settle(host) { trackers(in: host).count == 1 }
            let view = try #require(trackers(in: host).first)
            host.rootView = Named(name: "new", log: log)
            let entered = try event(.mouseEntered)
            settle(host) {
                view.mouseEntered(with: entered)
                return log.values.last == "new true"
            }
            #expect(log.values.last == "new true")
        }
    }

    @Test
    func stopsTrackingWhenRemoved() throws {
        try withHost(Removable(isShown: true)) { host in
            settle(host) { trackers(in: host).count == 1 }
            let view = try #require(trackers(in: host).first)
            host.rootView = Removable(isShown: false)
            settle(host) { view.trackingAreas.isEmpty }
            #expect(view.trackingAreas.isEmpty)
        }
    }

    @Test
    func tracksEveryViewOfAGroup() throws {
        let log = Log()
        try withHost(Pair(log: log)) { host in
            settle(host) { trackers(in: host).count == 2 }
            let views = trackers(in: host)
            #expect(views.count == 2)
            for view in views {
                view.mouseEntered(with: try event(.mouseEntered))
            }
            #expect(log.values == ["true", "true"])
        }
    }
}
#endif
