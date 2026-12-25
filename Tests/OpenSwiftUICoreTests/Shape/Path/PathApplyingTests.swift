// Copyright (C) 2026 Lubos Dolezel

#if canImport(CoreGraphics)
import CoreGraphics
import OpenSwiftUICore
import Testing

struct PathApplyingTests {
    private let rect = CGRect(x: 30, y: 10, width: 4, height: 2)
    private let shift = CGAffineTransform(translationX: -30, y: -10)
    /// x' = x + y, which keeps no rectangle a rectangle.
    private let shear = CGAffineTransform(a: 1, b: 0, c: 1, d: 1, tx: 0, ty: 0)

    private func expect(_ path: Path, covers expected: CGRect, sourceLocation: SourceLocation = #_sourceLocation) {
        let bounds = path.boundingRect
        for (actual, wanted) in [
            (bounds.minX, expected.minX), (bounds.minY, expected.minY),
            (bounds.width, expected.width), (bounds.height, expected.height),
        ] {
            #expect(abs(actual - wanted) < 0.01, "\(bounds)", sourceLocation: sourceLocation)
        }
    }

    @Test
    func emptyPathStaysEmpty() {
        #expect(Path().applying(shift).isEmpty)
        #expect(Path().applying(shear).isEmpty)
    }

    @Test
    func rectangle() {
        expect(Path(rect).applying(shift), covers: CGRect(x: 0, y: 0, width: 4, height: 2))
        expect(Path(rect).applying(shear), covers: CGRect(x: 40, y: 10, width: 6, height: 2))
    }

    @Test
    func ellipse() {
        let circle = Path(ellipseIn: CGRect(x: 30, y: 10, width: 2, height: 2))
        expect(circle.applying(shift), covers: CGRect(x: 0, y: 0, width: 2, height: 2))
        // The sheared unit circle about (42, 11) reaches the square root of two to either side.
        let half = 2.0.squareRoot()
        expect(circle.applying(shear), covers: CGRect(x: 42 - half, y: 10, width: 2 * half, height: 2))
    }

    @Test
    func roundedRectangle() {
        let path = Path(roundedRect: rect, cornerRadius: 0.5, style: .circular)
        expect(path.applying(shift), covers: CGRect(x: 0, y: 0, width: 4, height: 2))
        let sheared = path.applying(shear).boundingRect
        #expect(abs(sheared.minY - 10) < 0.01, "\(sheared)")
        #expect(abs(sheared.height - 2) < 0.01, "\(sheared)")
        #expect(sheared.width > 4 && sheared.width < 6)
    }

    @Test
    func strokedRectangleAwayFromTheOrigin() {
        let stroked = Path(rect).strokedPath(StrokeStyle(lineWidth: 2))
        expect(stroked, covers: CGRect(x: 29, y: 9, width: 6, height: 4))
        let moved = stroked.applying(CGAffineTransform(translationX: -29, y: -9))
        expect(moved, covers: CGRect(x: 0, y: 0, width: 6, height: 4))
        var before = 0, after = 0
        stroked.forEach { _ in before += 1 }
        moved.forEach { _ in after += 1 }
        #expect(before == after)
    }

    @Test
    func customPath() {
        var path = Path()
        path.move(to: CGPoint(x: 30, y: 10))
        path.addLine(to: CGPoint(x: 34, y: 10))
        path.addLine(to: CGPoint(x: 34, y: 12))
        expect(path.applying(shift), covers: CGRect(x: 0, y: 0, width: 4, height: 2))
        expect(path.applying(shear), covers: CGRect(x: 40, y: 10, width: 6, height: 2))
    }
}
#endif
