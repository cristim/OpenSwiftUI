public import OpenCoreGraphicsShims

@frozen
public struct LinearGradient: PrimitiveShapeStyle, View {
    public var gradient: Gradient
    public var startPoint: UnitPoint
    public var endPoint: UnitPoint

    public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) {
        self.gradient = gradient
        self.startPoint = startPoint
        self.endPoint = endPoint
    }

    public typealias Body = _ShapeView<Rectangle, Self>

    public func _apply(to shape: inout _ShapeStyle_Shape) {
        gradient._apply(kind: .linear, startPoint: startPoint, endPoint: endPoint, startRadius: 0, endRadius: 0, to: &shape)
    }
}

@frozen
public struct RadialGradient: PrimitiveShapeStyle, View {
    public var gradient: Gradient
    public var center: UnitPoint
    public var startRadius: CGFloat
    public var endRadius: CGFloat

    public init(gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        self.gradient = gradient
        self.center = center
        self.startRadius = startRadius
        self.endRadius = endRadius
    }

    public typealias Body = _ShapeView<Rectangle, Self>

    public func _apply(to shape: inout _ShapeStyle_Shape) {
        gradient._apply(kind: .radial, startPoint: center, endPoint: center, startRadius: startRadius, endRadius: endRadius, to: &shape)
    }
}

// Darling: a gradient used to resolve to the colour of its first stop. It is now a paint in the shape style pack, so the stops
// and the geometry reach the display list and the shape layer (GradientPaint). Operations other than resolving the style and
// the fallback colour are left as they were.
extension Gradient {
    package func _apply(
        kind: ResolvedGradient.Kind,
        startPoint: UnitPoint,
        endPoint: UnitPoint,
        startRadius: CGFloat,
        endRadius: CGFloat,
        colorSpace: ResolvedGradient.ColorSpace = .device,
        to shape: inout _ShapeStyle_Shape
    ) {
        switch shape.operation {
        case let .resolveStyle(name, levels):
            guard levels.lowerBound != levels.upperBound else { break }
            let resolved = ResolvedGradient(
                kind: kind, startPoint: startPoint, endPoint: endPoint, startRadius: startRadius, endRadius: endRadius,
                stops: colorSpace.drawingStops(stops.map {
                    .init(color: $0.color.provider.resolve(in: shape.environment), location: $0.location)
                }))
            shape.stylePack[name, levels.lowerBound] = _ShapeStyle_Pack.Style(.paint(_AnyResolvedPaint(GradientPaint(resolved))))
        case let .fallbackColor(level):
            shape.result = .color(shape.applyingOpacity(at: level, to: stops.first?.color ?? .clear))
        case .primaryStyle, .prepareText, .copyStyle, .modifyBackground, .multiLevel:
            break
        }
    }
}
