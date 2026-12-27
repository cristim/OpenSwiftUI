// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

private final class MarkerView: NSView {
    var name = ""
}

private struct Marker: NSViewRepresentable {
    let name: String

    func makeNSView(context: Context) -> MarkerView {
        let view = MarkerView(frame: .zero)
        view.name = name
        return view
    }

    func updateNSView(_ view: MarkerView, context: Context) {}
}

@MainActor
private func markerFrames(_ content: some View) -> [String: CGRect] {
    let frame = CGRect(x: 0, y: 0, width: 200, height: 200)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content.frame(width: 200, height: 200))
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    var frames: [String: CGRect] = [:]
    var pending: [NSView] = [host]
    while let view = pending.popLast() {
        if let marker = view as? MarkerView {
            frames[marker.name] = marker.convert(marker.bounds, to: host)
        }
        pending.append(contentsOf: view.subviews)
    }
    return frames
}

@ViewBuilder
private var children: some View {
    Marker(name: "a").frame(width: 30, height: 10)
    Marker(name: "b").frame(width: 50, height: 20)
}

@Test
@MainActor
@available(macOS 11.0, *)
func lazyVStackFillsTheWidth() throws {
    let lazy = markerFrames(LazyVStack(alignment: .leading, spacing: 7) { children }.background(Marker(name: "stack")))
    let eager = markerFrames(
        VStack(alignment: .leading, spacing: 7) { children }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Marker(name: "stack"))
    )
    #expect(lazy == eager)
    let a = try #require(lazy["a"])
    let b = try #require(lazy["b"])
    #expect(a.minX == 0)
    #expect(b.minX == 0)
    #expect(abs(b.midY - a.midY) == 22)
    #expect(lazy["stack"]?.size == CGSize(width: 200, height: 37))
    #expect(markerFrames(LazyVStack { children }) == markerFrames(VStack { children }.frame(maxWidth: .infinity)))
    let ideal = markerFrames(LazyVStack(spacing: 7) { children }.background(Marker(name: "stack")).fixedSize())
    // as wide as the first child, as on macOS 26.7.3
    #expect(ideal["stack"]?.size == CGSize(width: 30, height: 37))
}

@Test
@MainActor
@available(macOS 11.0, *)
func lazyHStackFillsTheHeight() throws {
    let lazy = markerFrames(LazyHStack(alignment: .bottom, spacing: 7) { children }.background(Marker(name: "stack")))
    let eager = markerFrames(
        HStack(alignment: .bottom, spacing: 7) { children }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .background(Marker(name: "stack"))
    )
    #expect(lazy == eager)
    let a = try #require(lazy["a"])
    let b = try #require(lazy["b"])
    #expect(a.maxY == 200)
    #expect(b.maxY == 200)
    #expect(b.midX - a.midX == 47)
    #expect(lazy["stack"]?.size == CGSize(width: 87, height: 200))
    #expect(markerFrames(LazyHStack { children }) == markerFrames(HStack { children }.frame(maxHeight: .infinity)))
    let ideal = markerFrames(LazyHStack(spacing: 7) { children }.background(Marker(name: "stack")).fixedSize())
    // as high as the first child, as on macOS 26
    #expect(ideal["stack"]?.size == CGSize(width: 87, height: 10))
}

@Test
@MainActor
@available(macOS 11.0, *)
func lazyHStackKeepsTextBelowTheBaselineInside() throws {
    let frames = markerFrames(LazyHStack(alignment: .firstTextBaseline) {
        Marker(name: "a").frame(width: 30, height: 10).alignmentGuide(.firstTextBaseline) { _ in 5 }
    })
    #expect(try #require(frames["a"]).maxY <= 200)
}
#endif
