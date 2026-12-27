//
//  GraphicsContextStateTests.swift
//  OpenSwiftUICoreTests

#if canImport(CoreGraphics)
import CoreGraphics
#endif
import OpenCoreGraphicsShims
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct GraphicsContextStateTests {
    private func makeContext() throws -> GraphicsContext {
        #if canImport(CoreGraphics)
        let bitmap = try #require(CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        return GraphicsContext(storage: .init(cgContext: bitmap, environment: .init()))
        #else
        return GraphicsContext(storage: .init())
        #endif
    }

    private func expect(_ transform: CGAffineTransform, equals expected: [CGFloat]) {
        let values = [transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty]
        #expect(zip(values, expected).allSatisfy { abs($0 - $1) < 1e-9 }, "\(values)")
    }

    @Test
    func layoutIsOneReference() {
        #expect(MemoryLayout<GraphicsContext>.size == MemoryLayout<UnsafeRawPointer>.size)
    }

    @Test
    func transformsApplyBeforeTheExistingOne() throws {
        var context = try makeContext()
        expect(context.transform, equals: [1, 0, 0, 1, 0, 0])
        context.translateBy(x: 10, y: 20)
        expect(context.transform, equals: [1, 0, 0, 1, 10, 20])
        context.scaleBy(x: 2, y: 3)
        expect(context.transform, equals: [2, 0, 0, 3, 10, 20])
        context.rotate(by: .degrees(90))
        expect(context.transform, equals: [0, 3, -2, 0, 10, 20])
        context.concatenate(CGAffineTransform(a: 1, b: 0, c: 0, d: 1, tx: 5, ty: 7))
        expect(context.transform, equals: [0, 3, -2, 0, -4, 35])
    }

    @Test
    func copyHasItsOwnState() throws {
        var context = try makeContext()
        context.opacity = 0.75
        var copy = context
        copy.opacity = 0.5
        copy.blendMode = .multiply
        copy.scaleBy(x: 2, y: 2)
        #expect(context.opacity == 0.75)
        #expect(context.blendMode == .normal)
        expect(context.transform, equals: [1, 0, 0, 1, 0, 0])
        #expect(copy.opacity == 0.5)
        #expect(copy.blendMode == .multiply)
        expect(copy.transform, equals: [2, 0, 0, 2, 0, 0])
    }
}

@Suite(.tags(.aigc))
struct GradientRampTests {
    private static let red = Color.Resolved(red: 1, green: 0, blue: 0, opacity: 1)
    private static let blue = Color.Resolved(red: 0, green: 0, blue: 1, opacity: 1)

    private func ramp(_ options: GraphicsContext.GradientOptions) -> GradientRamp {
        GradientRamp(stops: [.init(color: Self.red, location: 0), .init(color: Self.blue, location: 1)], options: options)
    }

    @Test
    func optionsHaveTheirRawValues() {
        #expect(GraphicsContext.GradientOptions.repeat.rawValue == 1)
        #expect(GraphicsContext.GradientOptions.mirror.rawValue == 2)
        #expect(GraphicsContext.GradientOptions.linearColor.rawValue == 4)
    }

    /// The blue component is the fraction of the way from red to blue.
    @Test(arguments: [
        (GraphicsContext.GradientOptions(), -0.25, Float(0)),
        ([], 0.25, 0.25),
        ([], 1.25, 1),
        (.repeat, -0.25, 0.75),
        (.repeat, 1.25, 0.25),
        (.mirror, -0.25, 0.25),
        (.mirror, 1.25, 0.75),
        (.mirror, 2.25, 0.25),
        ([.repeat, .mirror], 1.25, 0.75),
    ] as [(GraphicsContext.GradientOptions, CGFloat, Float)])
    func colorBeyondTheEnds(options: GraphicsContext.GradientOptions, location: CGFloat, blue: Float) {
        let color = ramp(options).color(at: location)
        #expect(abs(color.blue - blue) < 0.001)
        #expect(abs(color.red - (1 - blue)) < 0.001)
    }

    @Test
    func linearColorMixesInALinearSpace() {
        let color = ramp(.linearColor).color(at: 0.5)
        #expect(abs(color.linearRed - 0.5) < 0.001)
        #expect(abs(color.linearBlue - 0.5) < 0.001)
    }

    @Test
    func equalLocationsMakeAnEdge() {
        let ramp = GradientRamp(stops: [
            .init(color: Self.red, location: 0.5), .init(color: Self.blue, location: 0.5),
        ], options: [])
        #expect(ramp.color(at: 0.49) == Self.red)
        #expect(ramp.color(at: 0.51) == Self.blue)
    }
}
