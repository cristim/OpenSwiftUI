//
//  ScrollViewReaderTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@_spi(Private)
import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
final class ScrollCapture {
    var proxy: ScrollViewProxy?
    var action: () -> Void = {}

    func onAction(_ action: @escaping () -> Void) {
        self.action = action
    }

    func callAsFunction<Content: View>(_ proxy: ScrollViewProxy, _ content: Content) -> Content {
        self.proxy = proxy
        return content
    }
}

@MainActor
func scrollViews(in view: NSView) -> [NSScrollView] {
    let nested = view.subviews.flatMap { scrollViews(in: $0) }
    return (view as? NSScrollView).map { [$0] + nested } ?? nested
}

@MainActor
func settleScrollViews() async throws {
    try await Task.sleep(nanoseconds: 200_000_000)
}

/// Hosts `content` and hands `check` its scroll views, outermost first.
@MainActor
func withViewports<Content: View>(
    _ content: Content,
    check: (() -> [NSScrollView]) async throws -> Void
) async throws {
    let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content.frame(width: 100, height: 100))
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    try await settleScrollViews()
    try await check { scrollViews(in: host) }
}

struct ScrollTestRow: View {
    var body: some View {
        Color.red.frame(width: 100, height: 20)
    }
}

/// 100 rows of 20 points.
struct ScrollTestRows: View {
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0 ..< 100) { index in ScrollTestRow().id(index) }
        }
    }
}

private struct AppendingList: View {
    @State private var rows = Array(0 ..< 20)
    let capture: ScrollCapture

    var body: some View {
        ScrollViewReader { proxy in
            let _ = capture.onAction {
                rows.append(20)
                proxy.scrollTo(20, anchor: .bottom)
            }
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(rows, id: \.self) { _ in ScrollTestRow() }
                }
            }
        }
    }
}

@MainActor
@Suite(.serialized, .tags(.aigc))
struct ScrollViewReaderTests {
    nonisolated private static let anchored: [(UnitPoint?, CGFloat)] = [
        (.top, 1600), (.center, 1560), (.bottom, 1520), (nil, 1520),
    ]

    @Test(arguments: anchored)
    func scrollsToIdentifiedRow(anchor: UnitPoint?, y: CGFloat) async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in capture(proxy, ScrollView(showsIndicators: false) { ScrollTestRows() }) }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo(80, anchor: anchor)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == y)
            // Now wholly visible, so a nil anchor stays.
            capture.proxy?.scrollTo(80)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == y)
        }
    }

    @Test
    func findsStaticViewThroughPaddingAndOffset() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    Color.red.frame(width: 100, height: 200)
                    Color.blue.frame(width: 100, height: 20).id("target")
                    Color.red.frame(width: 100, height: 300)
                }
                .padding(.top, 30)
                .offset(y: 5)
            })
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo("target", anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 235)
        }
    }

    @Test
    func scrollsHorizontally() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(0 ..< 20) { index in Color.red.frame(width: 50, height: 20).id(index) }
                }
            })
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo(10, anchor: .leading)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin == CGPoint(x: 500, y: 0))
        }
    }

    @Test
    func scrollsFromOnAppearWhileScrollingIsDisabled() async throws {
        let content = ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) { ScrollTestRows() }
                .scrollDisabled(true)
                .onAppear { proxy.scrollTo(50, anchor: .top) }
        }
        try await withViewports(content) { views in
            #expect(views()[0].contentView.bounds.origin.y == 1000)
        }
    }

    @Test
    func reachesRowAppendedByTheSameAction() async throws {
        let capture = ScrollCapture()
        try await withViewports(AppendingList(capture: capture)) { views in
            capture.action()
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 320)
        }
    }

    @Test
    func unknownIDDoesNothingAndContentOffsetIsClamped() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in capture(proxy, ScrollView(showsIndicators: false) { ScrollTestRows() }) }
        try await withViewports(content) { views in
            capture.proxy?.setContentOffset(CGPoint(x: 40, y: 300))
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin == CGPoint(x: 0, y: 300))
            capture.proxy?.scrollTo(100)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 300)
            capture.proxy?.setContentOffset(CGPoint(x: 0, y: 5000))
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 1900)
            capture.proxy?.scrollTo(rect: CGRect(x: 0, y: 40, width: 100, height: 20), anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 40)
        }
    }

    @Test
    func readerInsideScrollViewScrollsIt() async throws {
        let capture = ScrollCapture()
        let content = ScrollView(showsIndicators: false) {
            ScrollViewReader { proxy in capture(proxy, ScrollTestRows()) }
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo(30, anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 600)
        }
    }

    @Test
    func onlyTheScrollViewContainingTheIDMoves() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 0) {
                            ForEach(0 ..< 20) { index in
                                Color.blue.frame(width: 50, height: 20).id("inner \(index)")
                            }
                        }
                    }
                    .frame(width: 100, height: 20)
                    ScrollTestRows()
                }
            })
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo("inner 10", anchor: .leading)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 0)
            #expect(views()[1].contentView.bounds.origin.x == 500)
        }
    }
}
#endif
