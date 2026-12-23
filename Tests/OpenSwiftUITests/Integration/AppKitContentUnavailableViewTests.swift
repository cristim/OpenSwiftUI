// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private final class ProbeView: NSView {
    var id = 0
}

private struct Probe: NSViewRepresentable {
    let id: Int

    func makeNSView(context: Context) -> ProbeView {
        ProbeView(frame: .zero)
    }

    func updateNSView(_ view: ProbeView, context: Context) {
        view.id = id
    }
}

/// Shows `content` in a 300 by 200 window and returns the probes' frames from the top left corner.
@MainActor
private func probeFrames<Content: View>(_ content: Content) -> [Int: CGRect] {
    let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
    let host = NSHostingView(rootView: content)
    host.frame = frame
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    host.layoutSubtreeIfNeeded()

    var frames: [Int: CGRect] = [:]
    func visit(_ view: NSView) {
        if let probe = view as? ProbeView {
            let rect = probe.convert(probe.bounds, to: host)
            let y = host.isFlipped ? rect.minY : host.bounds.height - rect.maxY
            frames[probe.id] = CGRect(x: rect.minX, y: y, width: rect.width, height: rect.height)
        }
        view.subviews.forEach(visit)
    }
    visit(host)
    return frames
}

@MainActor
struct AppKitContentUnavailableViewTests {
    private func probe(_ id: Int) -> some View {
        Probe(id: id).frame(width: 40, height: 20)
    }

    @Test
    func partsAreStackedAndCentered() throws {
        let frames = probeFrames(ContentUnavailableView {
            Label { probe(2) } icon: { probe(1) }
        } description: {
            probe(3)
        } actions: {
            probe(4)
        })
        let parts = try (1...4).map { try #require(frames[$0]) }
        for (upper, lower) in zip(parts, parts.dropFirst()) {
            #expect(upper.maxY < lower.minY)
        }
        #expect(parts.allSatisfy { $0.midX == 150 })
        #expect(abs(parts[0].minY - (200 - parts[3].maxY)) <= 1)
    }

    @Test
    func missingPartsTakeNoSpace() throws {
        let frames = probeFrames(ContentUnavailableView { probe(1) })
        #expect(frames == [1: CGRect(x: 130, y: 90, width: 40, height: 20)])
    }

    @Test
    func titleInitializersKeepTheirTypes() {
        typealias Titled = ContentUnavailableView<Label<Text, Image>, Text?, EmptyView>
        let name = "Name"
        let views: [Titled] = [
            ContentUnavailableView("Title", systemImage: "star"),
            ContentUnavailableView("Title", image: "star", description: Text("Why")),
            ContentUnavailableView(name, systemImage: "star"),
            ContentUnavailableView(name, image: "star", description: Text("Why")),
        ]
        #expect(views.count == 4)
    }
}
#endif
