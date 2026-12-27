// Copyright (C) 2026 Darling contributors

#if canImport(CoreGraphics)
import CoreGraphics

/// The set operations of Core Graphics on two paths.
enum PathOperation {
    case intersection, union, subtracting, symmetricDifference, lineIntersection, lineSubtraction

    /// Nil if a coordinate isn't finite.
    private func apply(_ a: CGPath, _ b: CGPath, _ eoFill: Bool) -> CGPath? {
        #if OPENSWIFTUI_DARLING
        // The C functions, because the methods of Darling's CGPath stop the program instead of returning nil.
        switch self {
        case .intersection: CGPathCreateCopyByIntersectingPath(a, b, eoFill)
        case .union: CGPathCreateCopyByUnioningPath(a, b, eoFill)
        case .subtracting: CGPathCreateCopyBySubtractingPath(a, b, eoFill)
        case .symmetricDifference: CGPathCreateCopyBySymmetricDifferenceOfPath(a, b, eoFill)
        case .lineIntersection: CGPathCreateCopyOfLineByIntersectingPath(a, b, eoFill)
        case .lineSubtraction: CGPathCreateCopyOfLineBySubtractingPath(a, b, eoFill)
        }
        #else
        guard #available(macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, *) else { return nil }
        let rule: CGPathFillRule = eoFill ? .evenOdd : .winding
        return switch self {
        case .intersection: a.intersection(b, using: rule)
        case .union: a.union(b, using: rule)
        case .subtracting: a.subtracting(b, using: rule)
        case .symmetricDifference: a.symmetricDifference(b, using: rule)
        case .lineIntersection: a.lineIntersection(b, using: rule)
        case .lineSubtraction: a.lineSubtracting(b, using: rule)
        }
        #endif
    }

    /// Combines two paths. One with a coordinate that isn't finite counts as empty, as on macOS 26.
    func callAsFunction(_ a: Path, _ b: Path, eoFill: Bool) -> Path {
        let a = a.cgPath, b = b.cgPath
        if let result = apply(a, b, eoFill) { return Path(result) }
        let empty = CGMutablePath()
        func finite(_ path: CGPath) -> CGPath { apply(path, empty, eoFill) == nil ? empty : path }
        return apply(finite(a), finite(b), eoFill).map { Path($0) } ?? Path()
    }
}

extension CGPath {
    /// The outline of the filled area, or nil if a coordinate isn't finite.
    func normalized(eoFill: Bool) -> CGPath? {
        #if OPENSWIFTUI_DARLING
        CGPathCreateCopyByNormalizing(self, eoFill)
        #else
        guard #available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) else { return nil }
        return normalized(using: eoFill ? .evenOdd : .winding)
        #endif
    }
}
#endif
