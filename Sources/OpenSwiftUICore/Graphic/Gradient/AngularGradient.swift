// Copyright (C) 2026 Lubos Dolezel

public import OpenCoreGraphicsShims

/// A gradient whose color changes with the angle around a center point.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct AngularGradient: PrimitiveShapeStyle, View {
    public var gradient: Gradient
    public var center: UnitPoint
    public var startAngle: Angle
    public var endAngle: Angle

    public init(gradient: Gradient, center: UnitPoint, startAngle: Angle = .zero, endAngle: Angle = .zero) {
        self.gradient = gradient
        self.center = center
        self.startAngle = startAngle
        self.endAngle = endAngle
    }

    /// A gradient that goes once around the center, starting at `angle`.
    public init(gradient: Gradient, center: UnitPoint, angle: Angle = .zero) {
        self.gradient = gradient
        self.center = center
        startAngle = angle
        endAngle = angle + .degrees(360)
    }

    public typealias Body = _ShapeView<Rectangle, Self>

    public func _apply(to shape: inout _ShapeStyle_Shape) {
        gradient._apply(
            kind: .angular(start: startAngle.radians, end: endAngle.radians),
            startPoint: center, endPoint: center, startRadius: 0, endRadius: 0, to: &shape
        )
    }
}
