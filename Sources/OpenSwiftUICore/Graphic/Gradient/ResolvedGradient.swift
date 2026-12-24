//
//  ResolvedGradient.swift
//  OpenSwiftUICore
//

//  Audited for 6.0.87
//  Status: Empty

public import OpenCoreGraphicsShims

package struct ResolvedGradient: Equatable {
    package enum Kind: Equatable {
        case linear
        case radial
        /// The angles are in radians, measured clockwise from the positive x axis.
        case angular(start: Double, end: Double)
    }

    package struct Stop: Equatable {
        package var color: Color.Resolved
        package var location: CGFloat
    }

    package enum ColorSpace: Hashable, Sendable {
        case device
        case linear
        case perceptual
    }

    // Darling: the geometry and the stops. The unit points are worked out where the bounds of the shape the gradient fills
    // are known (geometry(in:)), because a style is resolved before that; the radii are in points, as in SwiftUI.
    package var kind: Kind
    package var startPoint: UnitPoint
    package var endPoint: UnitPoint
    package var startRadius: CGFloat
    package var endRadius: CGFloat
    package var stops: [Stop]

    package func multiplyingOpacity(by factor: Float) -> ResolvedGradient {
        var copy = self
        copy.stops = stops.map { Stop(color: $0.color.multiplyingOpacity(by: factor), location: $0.location) }
        return copy
    }

    package func geometry(in bounds: CGRect) -> (start: CGPoint, end: CGPoint, startRadius: CGFloat, endRadius: CGFloat) {
        func point(_ unit: UnitPoint) -> CGPoint {
            CGPoint(x: bounds.minX + CGFloat(unit.x) * bounds.width, y: bounds.minY + CGFloat(unit.y) * bounds.height)
        }
        return (point(startPoint), point(endPoint), startRadius, endRadius)
    }
}

@frozen
public struct Gradient: Hashable, Sendable {
    @frozen
    public struct Stop: Hashable, Sendable {
        public var color: Color
        public var location: CGFloat

        public init(color: Color, location: CGFloat) {
            self.color = color
            self.location = location
        }
    }

    public var stops: [Stop]

    public init(stops: [Stop]) {
        self.stops = stops
    }

    public init(colors: [Color]) {
        let denominator = CGFloat(max(colors.count - 1, 1))
        self.stops = colors.enumerated().map { index, color in
            Stop(color: color, location: CGFloat(index) / denominator)
        }
    }

    package init(_ resolved: ResolvedGradient) {
        self.stops = []
    }
}
