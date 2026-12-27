// Copyright (C) 2026 Darling contributors

import OpenCoreGraphicsShims
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct ScrollGeometryActionTests {
    private func geometry(y: CGFloat) -> ScrollGeometry {
        ScrollGeometry(
            contentOffset: CGPoint(x: 0, y: y), contentSize: .zero, contentInsets: EdgeInsets(), containerSize: .zero
        )
    }

    // The sequence of old and new values that macOS 26.7.3 calls the action with.
    @Test
    func reportsTheFirstValueAndChanges() {
        let tracker = ScrollGeometryTracker<Int>()
        let transform: (ScrollGeometry) -> Int = { Int($0.contentOffset.y) }
        let first = tracker.change(to: geometry(y: 0), transform: transform)
        #expect(first?.old == 0 && first?.new == 0)
        #expect(tracker.change(to: geometry(y: 0), transform: transform) == nil)
        #expect(tracker.change(to: geometry(y: 0.5), transform: transform) == nil)
        let second = tracker.change(to: geometry(y: 20), transform: transform)
        #expect(second?.old == 0 && second?.new == 20)
        let other = tracker.change(to: geometry(y: 20)) { 5000 + Int($0.contentOffset.y) }
        #expect(other?.old == 20 && other?.new == 5020)
        #expect(tracker.geometry == geometry(y: 20))
    }
}
