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

@MainActor
struct AppKitContentMarginsTests {
    private var scroll: some View {
        ScrollView(.vertical, showsIndicators: true) {
            Color.red.frame(maxWidth: .infinity).frame(height: 300)
        }
    }

    private func frames<Content: View>(
        _ content: Content
    ) throws -> (hosted: CGRect, document: CGSize, scrollers: NSEdgeInsets) {
        var result: (CGRect, CGSize, NSEdgeInsets)?
        try withViewport(content.frame(width: 140, height: 110)) { viewport in
            let document = try #require(viewport.contentView.subviews.first)
            let hosted = try #require(document.subviews.first)
            result = (hosted.frame, document.frame.size, viewport.scrollerInsets)
        }
        return try #require(result)
    }

    private let insets = EdgeInsets(top: 1, leading: 2, bottom: 3, trailing: 4)

    @Test
    @available(macOS 14.0, *)
    func automaticMarginsInsetTheContentAndTheIndicators() throws {
        let (hosted, document, scrollers) = try frames(scroll.contentMargins(.all, insets))
        #expect(hosted.origin == CGPoint(x: 2, y: 1))
        #expect(hosted.width == document.width - 6)
        #expect(hosted.height == 300)
        #expect(document.height == 304)
        #expect(scrollers.top == 1 && scrollers.left == 2 && scrollers.bottom == 3 && scrollers.right == 4)
    }

    @Test
    @available(macOS 14.0, *)
    func aPlacementLeavesTheOtherPartAlone() throws {
        let content = try frames(scroll.contentMargins(.all, insets, for: .scrollContent))
        #expect(content.hosted.origin == CGPoint(x: 2, y: 1))
        #expect(content.scrollers.top == 0 && content.scrollers.right == 0)
        let indicators = try frames(scroll.contentMargins(.all, insets, for: .scrollIndicators))
        #expect(indicators.hosted.origin == .zero)
        #expect(indicators.document.height == 300)
        #expect(indicators.scrollers.top == 1 && indicators.scrollers.right == 4)
    }

    @Test
    @available(macOS 14.0, *)
    func aSpecificPlacementWinsOverAnAutomaticOne() throws {
        let both = scroll.contentMargins(7, for: .scrollContent).contentMargins(20)
        let (hosted, _, scrollers) = try frames(both)
        #expect(hosted.origin == CGPoint(x: 7, y: 7))
        #expect(scrollers.top == 20 && scrollers.left == 20)
    }

    @Test
    @available(macOS 14.0, *)
    func horizontalContentHasMarginsOnBothEnds() throws {
        let row = ScrollView(.horizontal) { Color.red.frame(width: 300, height: 20) }
        let (hosted, document, _) = try frames(row.contentMargins(.horizontal, 15))
        #expect(hosted.minX == 15 && hosted.width == 300)
        #expect(document.width == 330)
    }

    @Test
    @available(macOS 14.0, *)
    func aNestedScrollViewDoesNotRepeatTheMargins() throws {
        let nested = ScrollView {
            ScrollView(.horizontal) { Color.red.frame(width: 300, height: 20) }.frame(height: 30)
        }
        try withViewport(nested.contentMargins(20).frame(width: 140, height: 110)) { outer in
            func inner(_ view: NSView) -> NSScrollView? {
                view.subviews.lazy.compactMap { $0 as? NSScrollView ?? inner($0) }.first
            }
            let scroll = try #require(inner(outer.contentView))
            scroll.layoutSubtreeIfNeeded()
            let document = try #require(scroll.contentView.subviews.first)
            #expect(document.subviews.first?.frame.origin == .zero)
            #expect(document.frame.width == 300)
        }
    }

    @Test
    @available(macOS 14.0, *)
    func theInnerModifierWinsAndOtherEdgesAreKept() throws {
        let nested = scroll.contentMargins(.top, 10).contentMargins(.vertical, 20)
        let (hosted, document, _) = try frames(nested)
        #expect(hosted.minY == 10)
        #expect(document.height == 330)
    }

    @Test
    @available(macOS 14.0, *)
    func aNilLengthRestoresTheDefault() throws {
        let nested = scroll.contentMargins(.top, nil).contentMargins(.vertical, 20)
        #expect(try frames(nested).hosted.minY == 0)
    }

    @Test
    @available(macOS 14.0, *)
    func leadingIsOnTheRightInARightToLeftLayout() throws {
        let content = scroll.contentMargins(.leading, 30).environment(\.layoutDirection, .rightToLeft)
        let (hosted, document, scrollers) = try frames(content)
        #expect(hosted.minX == 0)
        #expect(hosted.maxX == document.width - 30)
        #expect(scrollers.right == 30 && scrollers.left == 0)
    }

    @Test
    @available(macOS 14.0, *)
    func marginsAreAddedToTheIdealSize() throws {
        let fixed = ScrollView { Color.red.frame(width: 50, height: 24) }
            .contentMargins(.all, 5)
            .fixedSize()
        try withViewport(fixed) { viewport in
            #expect(viewport.frame.size == CGSize(width: 60, height: 34))
        }
    }
}
#endif
