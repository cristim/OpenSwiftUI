// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private func scrollViewport(inside parent: NSView) -> NSScrollView? {
    if let viewport = parent as? NSScrollView {
        return viewport
    }
    return parent.subviews.lazy.compactMap { scrollViewport(inside: $0) }.first
}

@MainActor
private func withViewport<Content: View>(
    _ content: Content,
    check: (NSScrollView) throws -> Void
) throws {
    let frame = CGRect(x: 0, y: 0, width: 140, height: 110)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content)
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    let viewport = try #require(scrollViewport(inside: host))
    viewport.layoutSubtreeIfNeeded()
    try check(viewport)
}

@Test
@MainActor
func verticalScrollViewUsesRealDocumentAndHidesIndicators() throws {
    let scroll = ScrollView(.vertical, showsIndicators: false) {
        Color.red.frame(width: 350, height: 380)
    }
    try withViewport(scroll.frame(width: 140, height: 110)) { viewport in
        let document = try #require(viewport.contentView.subviews.first)
        #expect(!viewport.hasVerticalScroller && !viewport.hasHorizontalScroller)
        #expect(document.frame.width == viewport.contentView.bounds.width)
        #expect(document.frame.height >= 380)
        viewport.contentView.scroll(to: NSPoint(x: 45, y: 90))
        #expect(viewport.contentView.bounds.origin.x == 0)
        #expect(viewport.contentView.bounds.origin.y == 90)
    }
}

@Test
@MainActor
func shortScrollContentStartsAtTheTopOfTheViewport() throws {
    let scroll = ScrollView(.vertical, showsIndicators: false) {
        Color.red.frame(width: 50, height: 24)
    }
    try withViewport(scroll.frame(width: 140, height: 110)) { viewport in
        let document = try #require(viewport.contentView.subviews.first)
        let hosted = try #require(document.subviews.first)
        #expect(document.isFlipped)
        #expect(document.frame.height == viewport.contentView.bounds.height)
        #expect(hosted.frame.minY == 0)
        #expect(hosted.frame.height == 24)
    }
}

@Test
@MainActor
@available(macOS 13.0, *)
func scrollDisabledIsInheritedAndPreservesDocumentSize() throws {
    let scroll = ScrollView(.horizontal, showsIndicators: true) {
        Color.blue.frame(width: 380, height: 350)
    }
    let content = VStack { scroll.scrollDisabled(false) }.scrollDisabled(true)
    try withViewport(content.frame(width: 140, height: 110)) { viewport in
        let document = try #require(viewport.contentView.subviews.first)
        #expect(viewport.hasHorizontalScroller && !viewport.hasVerticalScroller)
        #expect(document.frame.width >= 380)
        #expect(document.frame.height == viewport.contentView.bounds.height)
        let original = viewport.contentView.bounds.origin
        viewport.contentView.scroll(to: NSPoint(x: original.x + 60, y: original.y))
        #expect(viewport.contentView.bounds.origin == original)
    }
}

@available(macOS 13.0, *)
private struct ProposalProbe: Layout {
    final class Record {
        var sizes: [CGSize] = []
    }

    let proposals: [ProposedViewSize]
    let record: Record

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        record.sizes = proposals.map { subviews[0].sizeThatFits($0) }
        return proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: .init(bounds.size))
    }
}

@Test(arguments: [Axis.Set.vertical, .horizontal, [.horizontal, .vertical]])
@MainActor
@available(macOS 13.0, *)
func scrollViewAnswersWithTheProposedSize(axes: Axis.Set) throws {
    // The content's ideal size, which only unspecified dimensions fall back to.
    let ideal = CGSize(width: 50, height: 24)
    let expected: [(ProposedViewSize, CGSize)] = [
        (.unspecified, ideal),
        (.zero, .zero),
        (ProposedViewSize(width: 140, height: 110), CGSize(width: 140, height: 110)),
        (.infinity, CGSize(width: CGFloat.infinity, height: .infinity)),
        (ProposedViewSize(width: .infinity, height: nil), CGSize(width: CGFloat.infinity, height: ideal.height)),
        (ProposedViewSize(width: nil, height: .infinity), CGSize(width: ideal.width, height: .infinity)),
    ]
    let record = ProposalProbe.Record()
    let probe = ProposalProbe(proposals: expected.map(\.0), record: record) {
        ScrollView(axes) {
            Color.red.frame(width: ideal.width, height: ideal.height)
        }
    }
    try withViewport(probe.frame(width: 140, height: 110)) { _ in
        #expect(record.sizes == expected.map(\.1))
    }
}

@Test
@MainActor
func scrollViewAsContentViewKeepsTheWindowContentSize() {
    let size = CGSize(width: 300, height: 160)
    let window = NSWindow(
        contentRect: CGRect(origin: .zero, size: size),
        styleMask: [.titled, .resizable],
        backing: .buffered,
        defer: false
    )
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: ScrollView { Text("a") })
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    // Where the host limits the window to its content's sizes.
    host.updateConstraints()
    #expect(window.contentRect(forFrameRect: window.frame).size == size)
    #expect(window.contentMaxSize.width >= size.width)
    #expect(window.contentMaxSize.height >= size.height)
}

@MainActor
private final class ExpandTrigger {
    var fire: (() -> Void)?
}

private struct ExpandableScrollContent: View {
    let trigger: ExpandTrigger
    @State private var expanded = false

    var body: some View {
        VStack(spacing: 0) {
            if expanded {
                Color.red.frame(height: 400)
            }
        }
        .onAppear {
            trigger.fire = { expanded = true }
        }
    }
}

@Test(arguments: [false, true])
@MainActor
func scrollViewGrowsWhenInnerStateExpandsFromEmpty(showsIndicators: Bool) throws {
    let trigger = ExpandTrigger()
    let scroll = ScrollView(.vertical, showsIndicators: showsIndicators) {
        ExpandableScrollContent(trigger: trigger)
    }
    try withViewport(scroll.frame(width: 140, height: 110)) { viewport in
        let document = try #require(viewport.contentView.subviews.first)
        let hosted = try #require(document.subviews.first)
        #expect(document.frame.height == 110)
        #expect(hosted.frame.height == 0)
        let fire = try #require(trigger.fire)
        fire()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        viewport.superview?.layoutSubtreeIfNeeded()
        viewport.layoutSubtreeIfNeeded()
        #expect(document.frame.height >= 400)
        #expect(hosted.frame.height >= 400)
    }
}

@Test
@MainActor
func scrollViewDoesNotMarkViewportDirtyDuringOwnLayout() throws {
    let scroll = ScrollView(.vertical, showsIndicators: false) {
        Color.red.frame(width: 140, height: 400)
    }
    try withViewport(scroll.frame(width: 140, height: 110)) { viewport in
        viewport.layoutSubtreeIfNeeded()
        #expect(!viewport.needsLayout)
    }
}
#endif
