//
//  TrimmedPathTests.swift
//  OpenSwiftUICoreTests

import Foundation
@testable import OpenSwiftUICore
import Testing
#if canImport(CoreGraphics)
import CoreGraphics
#endif

struct TrimmedPathTests {
    @Test
    func emptyPath() {
        let path = Path()

        #expect(path.trimmedPath(from: 0.25, to: 0.75).isEmpty)
    }

    @Test
    func fullRangeReturnsOriginalPath() {
        let path = Path(CGRect(x: 10, y: 20, width: 30, height: 40))

        #expect(path.trimmedPath(from: 0, to: 1) == path)
        #expect(path.trimmedPath(from: -1, to: 2) == path)
    }

    @Test(arguments: [
        (0.5, 0.5),
        (0.75, 0.25),
    ] as [(CGFloat, CGFloat)])
    func nonIncreasingRangeIsEmpty(from: CGFloat, to: CGFloat) {
        let path = Path(CGRect(x: 10, y: 20, width: 30, height: 40))

        #expect(path.trimmedPath(from: from, to: to).isEmpty)
    }

    // The expected elements are those of macOS 26.7.3.

    @Test(arguments: [
        (0.125, 0.375, [.move(to: CGPoint(x: 50, y: 0)), .line(to: CGPoint(x: 100, y: 0)), .line(to: CGPoint(x: 100, y: 50))]),
        (0.25, 0.5, [.move(to: CGPoint(x: 100, y: 0)), .line(to: CGPoint(x: 100, y: 100))]),
        // The line that closes the path counts, but a part isn't closed.
        (0.5, 1, [.move(to: CGPoint(x: 100, y: 100)), .line(to: CGPoint(x: 0, y: 100)), .line(to: .zero)]),
        (0.875, 1.5, [.move(to: CGPoint(x: 0, y: 50)), .line(to: .zero)]),
        (1, 2, []),
        (-1, 0, []),
    ] as [(CGFloat, CGFloat, [Path.Element])])
    func partOfClosedLines(from: CGFloat, to: CGFloat, expected: [Path.Element]) {
        let square: [Path.Element] = [
            .move(to: .zero), .line(to: CGPoint(x: 100, y: 0)), .line(to: CGPoint(x: 100, y: 100)),
            .line(to: CGPoint(x: 0, y: 100)), .closeSubpath,
        ]
        #expect(Path.trim(square, from: from, to: to) == expected)
    }

    @Test
    func fractionsApplyToTheLengthOfAllSubpaths() {
        // Two squares with an outline of 40 and 120.
        let squares: [Path.Element] = [
            .move(to: .zero), .line(to: CGPoint(x: 10, y: 0)), .line(to: CGPoint(x: 10, y: 10)), .line(to: CGPoint(x: 0, y: 10)), .closeSubpath,
            .move(to: CGPoint(x: 100, y: 0)), .line(to: CGPoint(x: 130, y: 0)), .line(to: CGPoint(x: 130, y: 30)),
            .line(to: CGPoint(x: 100, y: 30)), .closeSubpath,
        ]
        #expect(Path.trim(squares, from: 0, to: 0.5) == [
            .move(to: .zero), .line(to: CGPoint(x: 10, y: 0)), .line(to: CGPoint(x: 10, y: 10)), .line(to: CGPoint(x: 0, y: 10)),
            .line(to: .zero), .closeSubpath,
            .move(to: CGPoint(x: 100, y: 0)), .line(to: CGPoint(x: 130, y: 0)), .line(to: CGPoint(x: 130, y: 10)),
        ])
        #expect(Path.trim(squares, from: 0.125, to: 0.375) == [
            .move(to: CGPoint(x: 10, y: 10)), .line(to: CGPoint(x: 0, y: 10)), .line(to: .zero),
            .move(to: CGPoint(x: 100, y: 0)), .line(to: CGPoint(x: 120, y: 0)),
        ])
    }

    @Test
    func partOfACurve() throws {
        // A quarter of a circle with a radius of 50 around (50, 50), from (100, 50) to (50, 100).
        let quarter: [Path.Element] = [
            .move(to: CGPoint(x: 100, y: 50)),
            .curve(to: CGPoint(x: 50, y: 100), control1: CGPoint(x: 100, y: 77.614), control2: CGPoint(x: 77.614, y: 100)),
        ]
        let part = Path.trim(quarter, from: 0.5, to: 1)
        try #require(part.count == 2)
        guard case let .move(to: start) = part[0], case let .curve(to: end, control1: control1, control2: control2) = part[1] else {
            Issue.record("Expected a curve")
            return
        }
        #expect(end == CGPoint(x: 50, y: 100))
        for (point, expected) in [
            (start, CGPoint(x: 85.355, y: 85.355)), (control1, CGPoint(x: 76.307, y: 94.404)), (control2, CGPoint(x: 63.807, y: 100)),
        ] {
            #expect(abs(point.x - expected.x) < 0.01 && abs(point.y - expected.y) < 0.01)
        }
    }

    @Test
    func pathWithoutLengthHasNoPart() {
        #expect(Path.trim([.move(to: CGPoint(x: 5, y: 5))], from: 0, to: 0.5).isEmpty)
        #expect(Path.trim([.move(to: .zero), .line(to: .zero), .closeSubpath], from: 0.5, to: 1).isEmpty)
    }

    #if canImport(CoreGraphics)
    @Test
    func partialRectangle() {
        let trimmedPath = Path(CGRect(x: 0, y: 0, width: 100, height: 100))
            .trimmedPath(from: 0.125, to: 0.375)
        let expectedBounds = CGRect(x: 50, y: 0, width: 50, height: 50)

        #expect(!trimmedPath.isEmpty)
        #expect(trimmedPath.boundingRect == expectedBounds)

        let path = trimmedPath.cgPath

        #expect(path.boundingBoxOfPath == expectedBounds)
        #expect(path.currentPoint == CGPoint(x: 100, y: 50))
    }
    #endif
}
