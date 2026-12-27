//
//  ScrollAnchorOffsetTests.swift
//  OpenSwiftUICoreTests

import Foundation
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct ScrollAnchorOffsetTests {
    private let visible = CGRect(x: 0, y: 200, width: 100, height: 100)

    private static let anchored: [(UnitPoint, CGFloat)] = [(.top, 600), (.center, 560), (.bottom, 520)]

    @Test(arguments: anchored)
    func anchorAlignsTheSamePointOfViewAndViewport(anchor: UnitPoint, y: CGFloat) {
        let offset = ScrollAnchorRegistry.contentOffset(
            showing: CGRect(x: 40, y: 600, width: 10, height: 20),
            anchor: anchor,
            visible: visible,
            axes: .vertical
        )
        #expect(offset == CGPoint(x: 0, y: y))
    }

    // The view's y and height, then the expected content offset from y = 200.
    private static let minimal: [(CGFloat, CGFloat, CGFloat)] = [
        (220, 20, 200), // already visible
        (40, 20, 40), // above
        (600, 20, 520), // below
        (190, 20, 190), // cut by the top edge
        (150, 300, 200), // taller than and covering the viewport
        (260, 300, 260), // taller, starting inside
    ]

    @Test(arguments: minimal)
    func nilAnchorScrollsTheMinimumDistance(y: CGFloat, height: CGFloat, expected: CGFloat) {
        let offset = ScrollAnchorRegistry.contentOffset(
            showing: CGRect(x: 0, y: y, width: 100, height: height),
            anchor: nil,
            visible: visible,
            axes: .vertical
        )
        #expect(offset.y == expected)
    }

    @Test
    func onlyScrollableAxesMove() {
        let offset = ScrollAnchorRegistry.contentOffset(
            showing: CGRect(x: 600, y: 600, width: 20, height: 20),
            anchor: .topLeading,
            visible: visible,
            axes: .horizontal
        )
        #expect(offset == CGPoint(x: 600, y: 200))
    }

    private static let clamped: [(CGPoint, CGPoint)] = [
        (CGPoint(x: -5, y: -5), CGPoint(x: 0, y: 0)),
        (CGPoint(x: 50, y: 950), CGPoint(x: 0, y: 900)),
        (CGPoint(x: 0, y: 400), CGPoint(x: 0, y: 400)),
    ]

    @Test(arguments: clamped)
    func contentOffsetStaysInsideTheContent(offset: CGPoint, expected: CGPoint) {
        let result = ScrollAnchorRegistry.clampedContentOffset(
            offset,
            visibleSize: CGSize(width: 100, height: 100),
            contentSize: CGSize(width: 100, height: 1000)
        )
        #expect(result == expected)
    }
}
