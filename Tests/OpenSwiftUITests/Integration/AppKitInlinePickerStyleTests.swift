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
struct AppKitInlinePickerStyleTests {
    private func picker(selection: Int) -> some View {
        Picker("Choice", selection: .constant(selection)) {
            ForEach(1..<4) { Probe(id: $0).frame(width: 60, height: 20) }
        }
    }

    @Test
    func optionsAreAllShownBelowEachOther() throws {
        let frames = probeFrames(picker(selection: 2).pickerStyle(.inline))
        let options = try (1...3).map { try #require(frames[$0]) }
        #expect(options[0].maxY < options[1].minY && options[1].maxY < options[2].minY)
        #expect(options.allSatisfy { $0.minX == options[0].minX && $0.size == CGSize(width: 60, height: 20) })
    }

    @Test
    func layoutIsThatOfARadioGroup() {
        let inline = probeFrames(picker(selection: 2).pickerStyle(InlinePickerStyle()))
        #expect(inline.count == 3)
        #expect(inline == probeFrames(picker(selection: 2).pickerStyle(RadioGroupPickerStyle())))
    }
}
#endif
