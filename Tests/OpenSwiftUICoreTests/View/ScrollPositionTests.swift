// Copyright (C) 2026 Darling contributors

import OpenCoreGraphicsShims
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct ScrollPositionTests {
    @Test
    func startsAutomatic() {
        #expect(ScrollPosition(idType: Int.self).storage == .automatic)
        #expect(ScrollPosition() == ScrollPosition(idType: Never.self))
    }

    @Test
    func theIDTypeIsPartOfTheValue() {
        #expect(ScrollPosition(idType: Int.self) != ScrollPosition(idType: String.self))
    }

    @Test
    func settingTheSameOffsetIsNoChange() {
        var position = ScrollPosition(idType: Int.self)
        position.scrollTo(y: 40)
        #expect(position.storage == .y(40))
        #expect(position != ScrollPosition(idType: Int.self))
        let first = position
        position.scrollTo(y: 40)
        #expect(position == first)
        // Until the user has scrolled.
        position.storage = .user
        #expect(position != first)
        position.scrollTo(y: 40)
        #expect(position == first)
    }
}

@MainActor
private final class Viewport: ScrollAnchorViewport {
    var anchorGraph: ViewGraph { fatalError("Not used") }
    func updateAnchorGraph() {}
    func layoutForScrolling() {}
    func scroll(to rect: CGRect, anchor: UnitPoint?) {}
    func scroll(toContentOffset offset: CGPoint) {}
}

@MainActor
@Suite(.tags(.aigc))
struct ScrollAnchorRegistryFollowingTests {
    private let geometry = ScrollGeometry(
        contentOffset: CGPoint(x: 0, y: 5), contentSize: .zero, contentInsets: EdgeInsets(), containerSize: .zero
    )

    @Test
    func theFirstViewportIsFollowedByAllEnclosingRegistries() {
        let outer = ScrollAnchorRegistry(), inner = ScrollAnchorRegistry()
        inner.parent = outer
        var events: [String] = []
        outer.onGeometryChange = { events.append("outer \($0.contentOffset.y)") }
        outer.onUserScroll = { events.append("outer user") }
        inner.onUserScroll = { events.append("inner user") }
        let first = Viewport(), second = Viewport()
        inner.add(first)
        withKnownIssue("A second scroll view is a runtime issue") {
            inner.add(second)
        }
        inner.geometryDidChange(geometry, of: second)
        inner.userDidScroll(second)
        #expect(events.isEmpty)
        inner.geometryDidChange(geometry, of: first)
        inner.userDidScroll(first)
        #expect(events == ["outer 5.0", "inner user", "outer user"])
    }

    @Test
    func theNextViewportIsFollowedWhenTheFirstIsGone() {
        let registry = ScrollAnchorRegistry()
        var count = 0
        registry.onUserScroll = { count += 1 }
        let second = Viewport()
        do {
            let first = Viewport()
            registry.add(first)
            registry.add(second)
            registry.userDidScroll(second)
            #expect(count == 0)
            withExtendedLifetime(first) {}
        }
        registry.userDidScroll(second)
        #expect(count == 1)
    }

    @Test
    func anEnclosingViewportIsNotBelowTheParent() {
        let parent = ScrollAnchorRegistry(), reader = ScrollAnchorRegistry()
        reader.parent = parent
        var count = 0
        parent.onUserScroll = { count += 1 }
        let around = Viewport(), below = Viewport()
        reader.addEnclosing(around)
        reader.add(below)
        parent.userDidScroll(around)
        #expect(count == 0)
        reader.userDidScroll(below)
        #expect(count == 1)
    }
}
