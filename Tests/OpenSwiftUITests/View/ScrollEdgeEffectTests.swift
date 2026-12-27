// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@_spi(Private) @testable import OpenSwiftUI
import Testing

private struct EnvironmentReader: View {
    @Environment(\.self) private var environment
    let record: (EnvironmentValues) -> Void

    var body: some View {
        record(environment)
        return Color.red.frame(width: 50, height: 380)
    }
}

@MainActor
private func withHost<Content: View>(_ content: Content, check: (NSView) throws -> Void) rethrows {
    let frame = CGRect(x: 0, y: 0, width: 140, height: 110)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content)
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    try check(host)
}

@MainActor
private func scrollViewport(inside parent: NSView) -> NSScrollView? {
    if let viewport = parent as? NSScrollView {
        return viewport
    }
    return parent.subviews.lazy.compactMap { scrollViewport(inside: $0) }.first
}

@Test
@MainActor
@available(OpenSwiftUI_v7_0, *)
func nearerScrollEdgeModifiersWinPerEdge() throws {
    var recorded: EnvironmentValues?
    let content = EnvironmentReader { recorded = $0 }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .scrollEdgeEffectStyle(nil, for: .leading)
        .scrollEdgeEffectStyle(.hard, for: [.top, .bottom, .leading])
        .scrollEdgeEffectDisabled(false, for: .top)
        .scrollEdgeEffectDisabled(true)
        .scrollClipDisabled()
    withHost(content) { _ in }
    let values = try #require(recorded)
    #expect(values.scrollEdgeEffectStyles == [.top: .soft, .bottom: .hard])
    #expect(values.disabledScrollEdgeEffects == [.leading, .bottom, .trailing])
    #expect(values.scrollClippingDisabled)
}

@Test
@MainActor
@available(OpenSwiftUI_v7_0, *)
func scrollEdgeValuesReachScrolledContentWhichStillScrolls() throws {
    var recorded: EnvironmentValues?
    let content = ScrollView { EnvironmentReader { recorded = $0 } }
        .frame(width: 140, height: 110)
        .scrollClipDisabled()
        .scrollEdgeEffectStyle(.hard, for: .top)
    try withHost(content) { host in
        let viewport = try #require(scrollViewport(inside: host))
        viewport.layoutSubtreeIfNeeded()
        viewport.contentView.scroll(to: NSPoint(x: 0, y: 90))
        #expect(viewport.contentView.bounds.origin.y == 90)
    }
    let values = try #require(recorded)
    #expect(values.scrollEdgeEffectStyles == [.top: .hard])
    #expect(values.scrollClippingDisabled)
}

@Test
@MainActor
@available(OpenSwiftUI_v7_0, *)
func scrollPocketTagKeepsContent() {
    let base = Color.red
    #expect(type(of: base.scrollPocketTag_v1(style: .automatic)) == type(of: base))
}
#endif
