//
//  GradientPaint.swift
//  OpenSwiftUICore
//
//  Darling: a gradient as a paint, drawn into an image through Core Graphics (the pinned OpenSwiftUI draws no gradient).

package import OpenCoreGraphicsShims
#if canImport(Darwin)
public import CoreGraphics
import OpenSwiftUI_SPI
#endif

#if OPENSWIFTUI_DARLING
// Darling's CoreGraphics has these only as C functions; the names are the macOS SDK's.
private func makeCGGradient(_ space: CGColorSpace, _ components: [CGFloat], _ locations: [CGFloat]) -> CGGradient? {
    CGGradientCreateWithColorComponents(space, components, locations, locations.count)?.takeRetainedValue()
}

private extension CGContext {
    func setShouldAntialias(_ shouldAntialias: Bool) {
        CGContextSetShouldAntialias(self, shouldAntialias)
    }

    func drawLinearGradient(_ gradient: CGGradient, start: CGPoint, end: CGPoint, options: CGGradientDrawingOptions) {
        CGContextDrawLinearGradient(self, gradient, start, end, options)
    }

    func drawRadialGradient(
        _ gradient: CGGradient, startCenter: CGPoint, startRadius: CGFloat, endCenter: CGPoint, endRadius: CGFloat,
        options: CGGradientDrawingOptions
    ) {
        CGContextDrawRadialGradient(self, gradient, startCenter, startRadius, endCenter, endRadius, options)
    }

    func setFillColor(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        CGContextSetRGBFillColor(self, red, green, blue, alpha)
    }
}
#elseif canImport(Darwin)
private func makeCGGradient(_ space: CGColorSpace, _ components: [CGFloat], _ locations: [CGFloat]) -> CGGradient? {
    CGGradient(colorSpace: space, colorComponents: components, locations: locations, count: locations.count)
}
#endif

package struct GradientPaint: ResolvedPaint {
    package var gradient: ResolvedGradient

    package init(_ gradient: ResolvedGradient) {
        self.gradient = gradient
    }

    package var isOpaque: Bool { !gradient.stops.isEmpty && gradient.stops.allSatisfy { $0.color.opacity == 1 } }
    package var isClear: Bool { gradient.stops.allSatisfy(\.color.isClear) }
    package var resolvedGradient: ResolvedGradient? { gradient }
    package static var leafProtobufTag: CodableResolvedPaint.Tag? { nil }
    package func encode(to encoder: inout ProtobufEncoder) throws {}

    // GraphicsContext has no Core Graphics context in this OpenSwiftUI, so a gradient is drawn by the shape layer
    // (ShapeLayerHelper), which sets makeImage's result as the contents of the layer.
    package func draw(path: Path, style: PathDrawingStyle, in context: GraphicsContext, bounds: CGRect?) {
        _openSwiftUIUnimplementedFailure()
    }

    #if canImport(Darwin)
    /// The gradient clipped to `path`, as a bitmap of `size` points at `scale`. `path` and `bounds` (the rect of the shape,
    /// which the unit points refer to) are in the coordinates of the layer: origin at its top left, y down.
    package func makeImage(path: CGPath, bounds: CGRect, size: CGSize, scale: CGFloat) -> CGImage? {
        let width = Int((size.width * scale).rounded(.up))
        let height = Int((size.height * scale).rounded(.up))
        guard width > 0, height > 0, !gradient.stops.isEmpty,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = _CGBitmapContextCreate(width, height, space, CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // y down, in points, as the shape's own coordinates are.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        guard draw(in: context, path: path, bounds: bounds, style: FillStyle()) else { return nil }
        return context.makeImage()
    }

    /// Draws the gradient using the supplied path and the shape's local bounds.
    @discardableResult
    package func draw(in context: CGContext, path: CGPath, bounds: CGRect, style: FillStyle) -> Bool {
        guard !gradient.stops.isEmpty, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return false }
        let geometry = gradient.geometry(in: bounds)
        switch gradient.kind {
        case .linear where geometry.start == geometry.end: return false
        case .radial where !(geometry.endRadius > geometry.startRadius): return false
        case .linear, .radial, .angular: break
        }
        // Pass numeric components so Core Graphics needn't inspect each resolved CGColor.
        let locations = gradient.stops.map(\.location)
        let components = gradient.stops.flatMap { [CGFloat($0.color.red), CGFloat($0.color.green), CGFloat($0.color.blue), CGFloat($0.color.opacity)] }
        guard let cgGradient = makeCGGradient(space, components, locations) else { return false }

        context.saveGState()
        defer { context.restoreGState() }
        context.setShouldAntialias(style.isAntialiased)
        context.addPath(path)
        context.clip(using: style.isEOFilled ? .evenOdd : .winding)
        // Extend past both end points (CGGradientDrawingOptions: before start 1, after end 2).
        let options = CGGradientDrawingOptions(rawValue: 0x03)
        switch gradient.kind {
        case .linear:
            context.drawLinearGradient(cgGradient, start: geometry.start, end: geometry.end, options: options)
        case .radial:
            context.drawRadialGradient(
                cgGradient, startCenter: geometry.start, startRadius: geometry.startRadius,
                endCenter: geometry.end, endRadius: geometry.endRadius, options: options
            )
        case let .angular(start, end):
            drawAngular(in: context, center: geometry.start, bounds: bounds, start: start, end: end)
        }
        return true
    }

    // Core Graphics has no conic gradient here, so the turn is filled with narrow wedges of one color each. A sweep
    // of less than a turn leaves the rest to the two end colors, half each.
    private func drawAngular(in context: CGContext, center: CGPoint, bounds: CGRect, start: Double, end: Double) {
        let turn = 2 * Double.pi
        var sweep = end - start
        var first = start
        let reversed = sweep < 0
        if reversed {
            first = end
            sweep = -sweep
        }
        sweep = min(sweep, turn)
        let radius = Double(hypot(max(center.x - bounds.minX, bounds.maxX - center.x),
                                  max(center.y - bounds.minY, bounds.maxY - center.y))) + 1
        let count = 720
        let step = turn / Double(count)
        context.setShouldAntialias(false)
        for index in 0 ..< count {
            let offset = (Double(index) + 0.5) * step
            var location: Double
            if offset <= sweep {
                location = sweep > 0 ? offset / sweep : 0
            } else {
                location = offset - sweep < (turn - sweep) / 2 ? 1 : 0
            }
            if reversed {
                location = 1 - location
            }
            let color = color(at: CGFloat(location))
            context.setFillColor(
                red: CGFloat(color.red), green: CGFloat(color.green),
                blue: CGFloat(color.blue), alpha: CGFloat(color.opacity)
            )
            let angle = first + Double(index) * step
            // The wedges overlap slightly so that no seam shows between them.
            let next = angle + step * 1.5
            let wedge = CGMutablePath()
            wedge.move(to: center)
            wedge.addLine(to: CGPoint(x: Double(center.x) + radius * cos(angle), y: Double(center.y) + radius * sin(angle)))
            wedge.addLine(to: CGPoint(x: Double(center.x) + radius * cos(next), y: Double(center.y) + radius * sin(next)))
            wedge.closeSubpath()
            context.addPath(wedge)
            context.fillPath()
        }
    }

    private func color(at location: CGFloat) -> (red: Float, green: Float, blue: Float, opacity: Float) {
        let stops = gradient.stops
        func components(_ color: Color.Resolved) -> (Float, Float, Float, Float) {
            (color.red, color.green, color.blue, color.opacity)
        }
        guard let upper = stops.firstIndex(where: { $0.location >= location }) else {
            return components(stops[stops.count - 1].color)
        }
        guard upper > 0 else { return components(stops[0].color) }
        let a = stops[upper - 1], b = stops[upper]
        let t = b.location > a.location ? Float((location - a.location) / (b.location - a.location)) : 1
        let x = components(a.color), y = components(b.color)
        return (x.0 + (y.0 - x.0) * t, x.1 + (y.1 - x.1) * t, x.2 + (y.2 - x.2) * t, x.3 + (y.3 - x.3) * t)
    }
    #endif
}
