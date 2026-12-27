// Copyright (C) 2026 Darling contributors

public import OpenCoreGraphicsShims
#if canImport(CoreGraphics)
import CoreGraphics
import OpenSwiftUI_SPI

// Darling's CoreGraphics has these only as C functions.
private extension CGContext {
    #if OPENSWIFTUI_DARLING
    func setShouldAntialias(_ shouldAntialias: Bool) { CGContextSetShouldAntialias(self, shouldAntialias) }
    func setFillColor(_ color: CGColor) { CGContextSetFillColorWithColor(self, color) }
    func beginPath() { CGContextBeginPath(self) }
    func drawShading(_ shading: CGShading) { CGContextDrawShading(self, shading) }
    var clipBounds: CGRect { CGContextGetClipBoundingBox(self) }
    #else
    var clipBounds: CGRect { boundingBoxOfClipPath }
    #endif
}

private func makeAxialShading(
    _ space: CGColorSpace, _ start: CGPoint, _ end: CGPoint, _ function: CGFunction?
) -> CGShading? {
    guard let function else { return nil }
    #if OPENSWIFTUI_DARLING
    return CGShadingCreateAxial(space, start, end, function, true, true)
    #else
    return CGShading(
        axialSpace: space, start: start, end: end, function: function, extendStart: true, extendEnd: true
    )
    #endif
}

private func makeRadialShading(
    _ space: CGColorSpace, _ center: CGPoint, _ radius: CGFloat, _ function: CGFunction?
) -> CGShading? {
    guard let function else { return nil }
    #if OPENSWIFTUI_DARLING
    return CGShadingCreateRadial(space, center, 0, center, radius, function, true, true)
    #else
    return CGShading(
        radialSpace: space, start: center, startRadius: 0, end: center, endRadius: radius, function: function,
        extendStart: true, extendEnd: true
    )
    #endif
}

private extension GradientRamp {
    /// The colors between the first and the last location, as a function of a number from 0 to 1.
    func makeFunction() -> CGFunction? {
        var callbacks = CGFunctionCallbacks(
            version: 0,
            evaluate: { info, input, output in
                // Darling's header leaves the two pointers optional.
                let input: UnsafePointer<CGFloat>? = input, output: UnsafeMutablePointer<CGFloat>? = output
                guard let input, let output else { return }
                let ramp = Unmanaged<GradientRamp>.fromOpaque(info!).takeUnretainedValue()
                let color = ramp.color(at: ramp.first + (ramp.last - ramp.first) * input[0])
                output[0] = CGFloat(color.red)
                output[1] = CGFloat(color.green)
                output[2] = CGFloat(color.blue)
                output[3] = CGFloat(color.opacity)
            },
            releaseInfo: { Unmanaged<GradientRamp>.fromOpaque($0!).release() }
        )
        let info = Unmanaged.passRetained(self).toOpaque()
        let domain: [CGFloat] = [0, 1]
        let range: [CGFloat] = [0, 1, 0, 1, 0, 1, 0, 1]
        #if OPENSWIFTUI_DARLING
        return CGFunctionCreate(info, 1, domain, 4, range, &callbacks)
        #else
        return CGFunction(
            info: info, domainDimension: 1, domain: domain, rangeDimension: 4, range: range, callbacks: &callbacks
        )
        #endif
    }
}
#endif

@available(OpenSwiftUI_v3_0, *)
extension GraphicsContext {

    // MARK: - GraphicsContext.GradientOptions

    /// Options that change how a gradient shading picks its colors.
    @frozen
    public struct GradientOptions: OptionSet, Sendable {
        public let rawValue: UInt32

        @inlinable
        public init(rawValue: UInt32) {
            self.rawValue = rawValue
        }

        /// Starts the gradient again wherever it ends, in both directions.
        @inlinable
        public static var `repeat`: GradientOptions { Self(rawValue: 1 << 0) }

        /// Repeats the gradient in both directions, with every second copy
        /// running backward.
        ///
        /// This option takes precedence over ``repeat``.
        @inlinable
        public static var mirror: GradientOptions { Self(rawValue: 1 << 1) }

        /// Mixes neighboring colors in a linear color space.
        @inlinable
        public static var linearColor: GradientOptions { Self(rawValue: 1 << 2) }
    }

    // MARK: - GraphicsContext.Shading

    /// A color or gradient that you fill or outline a path with.
    public struct Shading: Sendable {
        package enum Storage: Sendable {
            case color(Color)
            case gradient(GradientShading)
        }

        package var storage: Storage

        /// Creates a shading that paints a solid color.
        public static func color(_ color: Color) -> Shading {
            Shading(storage: .color(color))
        }

        /// Creates a shading that paints a gradient along a line.
        ///
        /// Colors are constant perpendicular to the line. Beyond its ends the
        /// shading continues with the first and the last color, unless the
        /// options say otherwise.
        ///
        /// - Parameters:
        ///   - gradient: The colors.
        ///   - startPoint: The point of the first color, in user space.
        ///   - endPoint: The point of the last color, in user space.
        ///   - options: How the gradient picks its colors.
        public static func linearGradient(
            _ gradient: Gradient,
            startPoint: CGPoint,
            endPoint: CGPoint,
            options: GradientOptions = GradientOptions()
        ) -> Shading {
            Shading(storage: .gradient(GradientShading(
                gradient: gradient,
                geometry: .linear(start: startPoint, end: endPoint),
                options: options
            )))
        }

        /// Creates a shading that paints a gradient outward from a point.
        ///
        /// Inside the start radius and outside the end radius the shading
        /// continues with the first and the last color, unless the options say
        /// otherwise.
        ///
        /// - Parameters:
        ///   - gradient: The colors.
        ///   - center: The center of the circles of equal color, in user space.
        ///   - startRadius: The radius of the circle with the first color.
        ///   - endRadius: The radius of the circle with the last color.
        ///   - options: How the gradient picks its colors.
        public static func radialGradient(
            _ gradient: Gradient,
            center: CGPoint,
            startRadius: CGFloat,
            endRadius: CGFloat,
            options: GradientOptions = GradientOptions()
        ) -> Shading {
            Shading(storage: .gradient(GradientShading(
                gradient: gradient,
                geometry: .radial(center: center, startRadius: startRadius, endRadius: endRadius),
                options: options
            )))
        }

        #if canImport(CoreGraphics)
        /// Fills a path of the current user space. The caller restores the graphics state.
        func fill(_ path: CGPath, style: FillStyle, in context: CGContext, environment: EnvironmentValues) {
            context.setShouldAntialias(style.isAntialiased)
            context.beginPath()
            context.addPath(path)
            let rule: CGPathFillRule = style.isEOFilled ? .evenOdd : .winding
            switch storage {
            case let .color(color):
                context.setFillColor(color.provider.resolve(in: environment).cgColor)
                context.fillPath(using: rule)
            case let .gradient(gradient):
                context.clip(using: rule)
                gradient.draw(in: context, environment: environment)
            }
        }
        #endif
    }

    // MARK: - GradientShading

    package struct GradientShading: Sendable {
        package enum Geometry: Sendable {
            case linear(start: CGPoint, end: CGPoint)
            case radial(center: CGPoint, startRadius: CGFloat, endRadius: CGFloat)
        }

        package var gradient: Gradient
        package var geometry: Geometry
        package var options: GradientOptions

        #if canImport(CoreGraphics)
        /// Paints the clip of the context.
        func draw(in context: CGContext, environment: EnvironmentValues) {
            let bounds = context.clipBounds
            guard !gradient.stops.isEmpty, !bounds.isEmpty, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
            let ramp = GradientRamp(
                stops: gradient.stops.map {
                    .init(color: $0.color.provider.resolve(in: environment), location: $0.location)
                },
                options: options
            )
            // The shading covers the whole clip, and the ramp decides what is painted beyond the ends of the gradient.
            let shading: CGShading?
            switch geometry {
            case let .linear(start, end):
                let dx = end.x - start.x, dy = end.y - start.y
                let lengthSquared = dx * dx + dy * dy
                guard lengthSquared > 0 else {
                    // QUIRK: a line without a length paints the last color everywhere.
                    // Not documented. Evidence: black-box observation on macOS 26.7.3 (tier 2).
                    // Test: swiftui_gui_graphics_context.swift, "a linear gradient without a length"
                    context.setFillColor(ramp.color(at: 1).cgColor)
                    context.addPath(CGPath(rect: bounds, transform: nil))
                    context.fillPath()
                    return
                }
                let corners = [
                    (bounds.minX, bounds.minY), (bounds.maxX, bounds.minY),
                    (bounds.minX, bounds.maxY), (bounds.maxX, bounds.maxY),
                ].map { x, y in ((x - start.x) * dx + (y - start.y) * dy) / lengthSquared }
                ramp.first = corners.min()!
                ramp.last = corners.max()!
                shading = makeAxialShading(
                    space,
                    CGPoint(x: start.x + dx * ramp.first, y: start.y + dy * ramp.first),
                    CGPoint(x: start.x + dx * ramp.last, y: start.y + dy * ramp.last),
                    ramp.makeFunction()
                )
            case let .radial(center, startRadius, endRadius):
                let radius = hypot(
                    max(abs(bounds.minX - center.x), abs(bounds.maxX - center.x)),
                    max(abs(bounds.minY - center.y), abs(bounds.maxY - center.y))
                )
                // QUIRK: equal radii paint the last color inside the circle and the first color outside it, as if the
                // end radius were slightly smaller.
                // Not documented. Evidence: black-box observation on macOS 26.7.3 (tier 2).
                // Test: swiftui_gui_graphics_context.swift, "a radial gradient with equal radii"
                let width = startRadius == endRadius ? -.ulpOfOne : endRadius - startRadius
                ramp.first = -startRadius / width
                ramp.last = (radius - startRadius) / width
                shading = makeRadialShading(space, center, radius, ramp.makeFunction())
            }
            if let shading {
                context.drawShading(shading)
            }
        }
        #endif
    }
}

// MARK: - GradientRamp

/// The colors of a gradient. A shading takes them between two locations, which can lie beyond the ends of the gradient.
final class GradientRamp {
    let stops: [ResolvedGradient.Stop]
    let options: GraphicsContext.GradientOptions
    var first: CGFloat = 0
    var last: CGFloat = 1

    init(stops: [ResolvedGradient.Stop], options: GraphicsContext.GradientOptions) {
        self.stops = stops
        self.options = options
    }

    func color(at location: CGFloat) -> Color.Resolved {
        var location = location
        if options.contains(.mirror) {
            location = abs(location.remainder(dividingBy: 2))
        } else if options.contains(.repeat) {
            location -= location.rounded(.down)
        }
        guard let upper = stops.firstIndex(where: { $0.location >= location }) else {
            return stops[stops.count - 1].color
        }
        guard upper > 0 else { return stops[0].color }
        let a = stops[upper - 1], b = stops[upper]
        let space: ResolvedGradient.ColorSpace = options.contains(.linearColor) ? .linear : .device
        return space.mix(a.color, b.color, by: Float((location - a.location) / (b.location - a.location)))
    }
}
