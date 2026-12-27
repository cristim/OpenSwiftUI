//
//  PathOperationTests.swift
//  OpenSwiftUICoreTests

import Foundation
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing
#if canImport(CoreGraphics)
import CoreGraphics
#endif

@Suite(.tags(.aigc))
struct PathOperationTests {
    private let square = CGRect(x: 0, y: 0, width: 100, height: 100)

    @Test
    func offset() {
        let moved = CGRect(x: 3, y: -4, width: 100, height: 100)
        #expect(Path(square).offsetBy(dx: 3, dy: -4) == Path(moved))
        #expect(Path(ellipseIn: square).offsetBy(dx: 3, dy: -4) == Path(ellipseIn: moved))
        #expect(Path().offsetBy(dx: 3, dy: -4).isEmpty)
    }

    #if canImport(CoreGraphics)
    /// Whether a point is in only the first square, in both and in only the second one.
    @Test(arguments: [
        ({ $0.union($1) }, [true, true, true]),
        ({ $0.subtracting($1) }, [true, false, false]),
        ({ $0.intersection($1) }, [false, true, false]),
        ({ $0.symmetricDifference($1) }, [true, false, true]),
    ] as [(@Sendable (Path, Path) -> Path, [Bool])])
    func operation(_ operation: @Sendable (Path, Path) -> Path, expected: [Bool]) {
        let result = operation(Path(square), Path(square.offsetBy(dx: 50, dy: 50))).cgPath
        #expect([25, 75, 125].map { result.contains(CGPoint(x: $0, y: $0)) } == expected)
    }

    @Test
    func lines() {
        var line = Path()
        line.move(to: CGPoint(x: -20, y: 50))
        line.addLine(to: CGPoint(x: 120, y: 50))
        // Core Graphics returns coordinates like 7.5e-08 for 0.
        func isNear(_ a: CGRect, _ b: CGRect) -> Bool {
            zip([a.minX, a.minY, a.width, a.height], [b.minX, b.minY, b.width, b.height]).allSatisfy { abs($0 - $1) < 1e-4 }
        }
        #expect(isNear(line.lineIntersection(Path(square)).boundingRect, CGRect(x: 0, y: 50, width: 100, height: 0)))
        #expect(isNear(line.lineSubtraction(Path(square)).boundingRect, CGRect(x: -20, y: 50, width: 140, height: 0)))
    }

    @Test
    func evenOddFillLeavesAHole() {
        var nested = Path(square)
        nested.addRect(square.insetBy(dx: 30, dy: 30))
        let center = CGPoint(x: 50, y: 50)
        #expect(!nested.normalized().cgPath.contains(center))
        #expect(nested.normalized(eoFill: false).cgPath.contains(center))
        #expect(!nested.union(Path(), eoFill: true).cgPath.contains(center))
    }

    @Test(arguments: [CGRect.null, CGRect(x: 0, y: CGFloat.nan, width: 1, height: 1)])
    func unusablePathCountsAsEmpty(_ rect: CGRect) {
        #expect(Path(square).union(Path(rect)).boundingRect == square)
        #expect(Path(square).intersection(Path(rect)).isEmpty)
    }
    #endif
}
