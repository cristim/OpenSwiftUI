//
//  AppKitBottomBarTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@_spi(Private) import OpenSwiftUI
@_spi(Private) import OpenSwiftUICore
import Testing

private struct Probe: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ view: NSView, context: Context) {}
}

@MainActor
struct AppKitBottomBarTests {
    private func frame(of probe: NSView, in content: some View) -> CGRect {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: content)
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        host.layoutSubtreeIfNeeded()
        return probe.convert(probe.bounds, to: host)
    }

    // GUESS, like bottomBar itself: it lays out like safeAreaBar at the bottom edge.
    @Test
    @available(macOS 26.0, *)
    func bottomBarTakesItsHeightFromTheBottomOfTheContent() {
        let content = NSView()
        let bar = NSView()
        let barView = { Probe(view: bar).frame(height: 40) }
        let contentFrame = frame(of: content, in: Probe(view: content).bottomBar(content: barView))
        let barFrame = frame(of: bar, in: Color.clear.bottomBar(content: barView))
        #expect(barFrame.height == 40 && barFrame.maxY == 200)
        #expect(contentFrame.minY == 0 && contentFrame.maxY <= barFrame.minY)
    }
}
#endif
