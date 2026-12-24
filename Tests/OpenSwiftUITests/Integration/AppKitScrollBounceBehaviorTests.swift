// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private func scrollView(in parent: NSView) -> NSScrollView? {
    parent as? NSScrollView ?? parent.subviews.lazy.compactMap { scrollView(in: $0) }.first
}

private func elasticity(of scroll: NSScrollView) -> [NSScrollView.Elasticity] {
    [scroll.horizontalScrollElasticity, scroll.verticalScrollElasticity]
}

/// The horizontal and vertical elasticity of the scroll view in `content`, shown at 140 by 110.
/// `nested` reads the scroll view inside that one; `replacement` is shown in place of `content` first.
@MainActor
private func elasticity<Content: View>(
    _ content: Content,
    nested: Bool = false,
    replacement: Content? = nil
) throws -> [NSScrollView.Elasticity] {
    let frame = CGRect(x: 0, y: 0, width: 140, height: 110)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content.frame(width: 140, height: 110))
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    let scroll = try #require(scrollView(in: host))
    scroll.layoutSubtreeIfNeeded()
    if let replacement {
        host.rootView = replacement.frame(width: 140, height: 110)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        host.layoutSubtreeIfNeeded()
        scroll.layoutSubtreeIfNeeded()
    }
    guard nested else { return elasticity(of: scroll) }
    let inner = try #require(scroll.documentView.flatMap { scrollView(in: $0) })
    inner.layoutSubtreeIfNeeded()
    return elasticity(of: inner)
}

@MainActor
struct AppKitScrollBounceBehaviorTests {
    private func scroll(height: CGFloat) -> some View {
        ScrollView { Color.red.frame(width: 50, height: height) }
    }

    @Test
    @available(macOS 13.3, *)
    func systemBehaviorIsTheDefault() throws {
        #expect(try elasticity(scroll(height: 20)) == [.automatic, .automatic])
        let reset = scroll(height: 20).scrollBounceBehavior(.automatic).scrollBounceBehavior(.always)
        #expect(try elasticity(reset) == [.automatic, .automatic])
    }

    @Test
    @available(macOS 13.3, *)
    func basedOnSizeStopsBouncingWhenTheContentFits() throws {
        #expect(try elasticity(scroll(height: 20).scrollBounceBehavior(.basedOnSize)) == [.automatic, .none])
        #expect(try elasticity(scroll(height: 110).scrollBounceBehavior(.basedOnSize)) == [.automatic, .none])
        #expect(try elasticity(scroll(height: 300).scrollBounceBehavior(.basedOnSize)) == [.automatic, .allowed])
    }

    @Test
    @available(macOS 13.3, *)
    func basedOnSizeFollowsTheContent() throws {
        let small = scroll(height: 20).scrollBounceBehavior(.basedOnSize)
        let large = scroll(height: 300).scrollBounceBehavior(.basedOnSize)
        #expect(try elasticity(small, replacement: large) == [.automatic, .allowed])
        #expect(try elasticity(large, replacement: small) == [.automatic, .none])
    }

    @Test
    @available(macOS 13.3, *)
    func axesAreSetOneByOne() throws {
        let both = ScrollView([.horizontal, .vertical]) { Color.red.frame(width: 50, height: 20) }
            .scrollBounceBehavior(.always, axes: .horizontal)
            .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
        #expect(try elasticity(both) == [.allowed, .none])
    }

    @Test
    @available(macOS 13.3, *)
    func anAxisThatDoesNotScrollIsLeftAlone() throws {
        let vertical = scroll(height: 20).scrollBounceBehavior(.always, axes: .horizontal)
        #expect(try elasticity(vertical) == [.automatic, .automatic])
    }

    @Test
    @available(macOS 13.3, *)
    func nestedScrollViewsInheritOnlyTheOtherAxes() throws {
        let sameAxis = ScrollView { scroll(height: 20).frame(height: 50) }.scrollBounceBehavior(.always)
        #expect(try elasticity(sameAxis) == [.automatic, .allowed])
        #expect(try elasticity(sameAxis, nested: true) == [.automatic, .automatic])
        let otherAxis = ScrollView(.horizontal) { scroll(height: 20).frame(width: 50, height: 50) }
            .scrollBounceBehavior(.always)
        #expect(try elasticity(otherAxis, nested: true) == [.automatic, .allowed])
    }
}
#endif
