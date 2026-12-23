// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

private struct Probe: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ view: NSView, context: Context) {}
}

@MainActor
@Suite(.serialized)
struct AppKitContainerRelativeFrameTests {
    private let probe = NSView()

    private func show(_ content: some View) -> NSWindow {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content)
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        layout(window)
        return window
    }

    private func layout(_ window: NSWindow) {
        window.contentView?.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        window.contentView?.layoutSubtreeIfNeeded()
    }

    /// The size of the probe behind `content`, inside a parent that offers only 50 by 50 points.
    private func size(_ content: some View) -> CGSize {
        let window = show(content.background { Probe(view: probe) }.frame(width: 50, height: 50))
        defer { window.close() }
        return probe.frame.size
    }

    @Test
    @available(macOS 14.0, *)
    func theWindowIsAContainer() {
        #expect(size(Color.red.containerRelativeFrame([.horizontal, .vertical])) == CGSize(width: 300, height: 200))
        #expect(size(Color.red.containerRelativeFrame(.vertical)) == CGSize(width: 50, height: 200))
    }

    @Test
    @available(macOS 14.0, *)
    func aCustomLengthGetsTheAxis() {
        let content = Color.red.containerRelativeFrame([.horizontal, .vertical]) { length, axis in
            axis == .vertical ? length / 4 : length / 3
        }
        #expect(size(content) == CGSize(width: 100, height: 50))
    }

    @Test
    @available(macOS 14.0, *)
    func theAlignmentPlacesTheContent() {
        let content = Probe(view: probe).frame(width: 20, height: 10)
            .containerRelativeFrame([.horizontal, .vertical], alignment: .topTrailing)
        let window = show(content)
        defer { window.close() }
        #expect(probe.convert(probe.bounds, to: window.contentView) == CGRect(x: 280, y: 0, width: 20, height: 10))
    }

    @Test
    @available(macOS 14.0, *)
    func aScrollViewIsTheContainerOfItsContent() {
        let item = Color.red.containerRelativeFrame(.horizontal, count: 4, span: 3, spacing: 10)
        let content = ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                item.background { Probe(view: probe) }
                item
            }
        }
        let window = show(content.frame(width: 130, height: 80))
        defer { window.close() }
        // Four columns share the 130 points less three gaps; three columns and two gaps are one item.
        #expect(probe.frame.width == 95)
    }

    @Test
    @available(macOS 14.0, *)
    func aScrollViewIsMeasuredWithItsContainer() {
        // The outer scroll view offers no height, so that of the inner one comes from its content.
        let content = ScrollView(showsIndicators: false) {
            ScrollView(.horizontal, showsIndicators: false) {
                Color.red.aspectRatio(2, contentMode: .fit).containerRelativeFrame(.horizontal)
            }
            .background { Probe(view: probe) }
        }
        let window = show(content)
        defer { window.close() }
        #expect(probe.frame.size == CGSize(width: 300, height: 150))
    }

    @Test
    @available(macOS 14.0, *)
    func measuringDoesNotChangeTheFrame() {
        _ = NSApplication.shared
        let controller = NSHostingController(rootView: ScrollView(showsIndicators: false) {
            Color.red.containerRelativeFrame(.horizontal).frame(height: 50).background { Probe(view: probe) }
        })
        controller.sizingOptions = []
        let window = NSWindow(contentViewController: controller)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.setContentSize(CGSize(width: 300, height: 200))
        layout(window)
        #expect(probe.frame.width == 300)
        #expect(controller.sizeThatFits(in: CGSize(width: 100, height: 100)) == CGSize(width: 100, height: 100))
        layout(window)
        #expect(probe.frame.width == 300)
    }

    @Test
    @available(macOS 14.0, *)
    func theFrameFollowsTheContainer() {
        let content = ScrollView(showsIndicators: false) {
            Color.red.containerRelativeFrame([.horizontal, .vertical]).background { Probe(view: probe) }
        }
        let window = show(content)
        defer { window.close() }
        #expect(probe.frame.size == CGSize(width: 300, height: 200))
        window.setContentSize(CGSize(width: 240, height: 150))
        layout(window)
        #expect(probe.frame.size == CGSize(width: 240, height: 150))
    }
}
#endif
