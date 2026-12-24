// Copyright (C) 2026 Lubos Dolezel

#if canImport(CoreGraphics)
import CoreGraphics
@testable import OpenSwiftUICore
import Testing

struct ImagePaintTests {
    private static let colors: [Character: [UInt8]] = [
        "R": [255, 0, 0, 255], "G": [0, 255, 0, 255], "B": [0, 0, 255, 255], "W": [255, 255, 255, 255], ".": [0, 0, 0, 0],
        // Half transparent red.
        "h": [128, 0, 0, 128],
    ]

    private func bitmap(width: Int, height: Int) throws -> CGContext {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        return try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ))
    }

    /// An image whose rows, from the top, are the given letters.
    private func image(_ rows: [String]) throws -> CGImage {
        let context = try bitmap(width: rows[0].count, height: rows.count)
        let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        for (index, color) in rows.joined().enumerated() {
            for (channel, value) in try #require(Self.colors[color]).enumerated() {
                data[index * 4 + channel] = value
            }
        }
        return try #require(context.makeImage())
    }

    /// Fills `path` (the whole canvas by default) and returns the pixels as letters, top row first.
    private func render(
        _ paint: ImagePaint, width: Int, height: Int, path: CGRect? = nil, origin: CGPoint = .zero
    ) throws -> [String] {
        let canvas = CGRect(x: 0, y: 0, width: width, height: height)
        let resolved = paint.resolvedPaint(in: EnvironmentValues())
        let result = try #require(resolved.makeImage(
            path: CGPath(rect: path ?? canvas, transform: nil),
            bounds: CGRect(origin: origin, size: canvas.size), size: canvas.size, scale: 1
        ))
        let context = try bitmap(width: width, height: height)
        context.draw(result, in: canvas)
        let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        return (0 ..< height).map { y in
            String((0 ..< width).map { x in
                let pixel = (0 ..< 4).map { data[(y * width + x) * 4 + $0] }
                return Self.colors.first { $0.value == pixel }?.key ?? "?"
            })
        }
    }

    private func paint(
        _ rows: [String], orientation: Image.Orientation = .up,
        sourceRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1), scale: CGFloat = 1
    ) throws -> ImagePaint {
        let cgImage = try image(rows)
        return ImagePaint(
            image: Image(decorative: cgImage, scale: 1, orientation: orientation), sourceRect: sourceRect, scale: scale
        )
    }

    @Test
    func repeatsTheImageUprightFromTheOriginOfTheBounds() throws {
        let paint = try paint(["RG", "BW"])
        let atZero = try render(paint, width: 5, height: 3)
        #expect(atZero == ["RGRGR", "BWBWB", "RGRGR"])
        let moved = try render(paint, width: 4, height: 3, origin: CGPoint(x: 1, y: 1))
        #expect(moved == ["WBWB", "GRGR", "WBWB"])
    }

    @Test
    func clipsToThePathWithoutMovingTheTiles() throws {
        let pixels = try render(paint(["RG", "BW"]), width: 4, height: 4, path: CGRect(x: 1, y: 1, width: 2, height: 2))
        #expect(pixels == ["....", ".WB.", ".GR.", "...."])
    }

    @Test
    func repeatsOnlyTheSourceRect() throws {
        let rightHalf = try paint(["RG", "BW"], sourceRect: CGRect(x: 0.5, y: 0, width: 0.5, height: 1))
        let pixels = try render(rightHalf, width: 3, height: 3)
        #expect(pixels == ["GGG", "WWW", "GGG"])
    }

    @Test(arguments: [
        (Image.Orientation.up, ["RGRG", "RGRG"]),
        (Image.Orientation.down, ["GRGR", "GRGR"]),
        (Image.Orientation.right, ["RRRR", "GGGG"]),
        (Image.Orientation.left, ["GGGG", "RRRR"]),
    ])
    func appliesTheOrientation(orientation: Image.Orientation, expected: [String]) throws {
        let pixels = try render(paint(["RG"], orientation: orientation), width: 4, height: 2)
        #expect(pixels == expected)
    }

    @Test
    func scaleEnlargesTheTiles() throws {
        let rows = Array(repeating: "RRRRGGGG", count: 4) + Array(repeating: "BBBBWWWW", count: 4)
        let pixels = try render(paint(rows, scale: 2), width: 32, height: 16)
        // Pixels well inside each enlarged quadrant, away from filtered edges.
        let samples = [4, 12].map { y in String([4, 12, 20, 28].map { x in Array(pixels[y])[x] }) }
        #expect(samples == ["RGRG", "BWBW"])
    }

    @Test
    func tilesOfOnePointFillALargeShape() throws {
        let pixels = try render(paint(["R"]), width: 300, height: 200)
        #expect(pixels == Array(repeating: String(repeating: "R", count: 300), count: 200))
    }

    @Test
    func blocksOfTilesStayInStepWithTheOrigin() throws {
        let pixels = try render(paint(["RG", "BW"]), width: 300, height: 100, origin: CGPoint(x: 1, y: 1))
        let expected = (0 ..< 100).map { y in String(repeating: y.isMultiple(of: 2) ? "WB" : "GR", count: 150) }
        #expect(pixels == expected)
    }

    /// A translucent tile composited twice along a seam, or not at all, would show another pixel.
    @Test(arguments: [(CGFloat(1.3), 200), (1.3, 50), (2.7, 200), (10.5, 200)])
    func translucentTilesLeaveNoSeams(scale: CGFloat, side: Int) throws {
        let pixels = try render(paint(["h"], scale: scale), width: side, height: side)
        #expect(pixels == Array(repeating: String(repeating: "h", count: side), count: side))
    }

    @Test
    func fillsAPixelThatThePathCoversInPart() throws {
        // The second tile ends at 10.4, which rounds to 10, yet the path reaches into the pixel after it.
        let paint = try paint(["R"], scale: 5.2)
        let rows = try render(paint, width: 12, height: 1, path: CGRect(x: 0, y: 0, width: 10.4, height: 1))
        #expect(rows == ["RRRRRRRRRR?."])
    }

    @Test
    func coversOnlyWhatTheContextCanShow() throws {
        // Without the clip this would be millions of draws.
        let context = try bitmap(width: 8, height: 8)
        let resolved = try paint(["R"], scale: 4).resolvedPaint(in: EnvironmentValues())
        let huge = CGRect(x: 0, y: 0, width: 2_000_000, height: 2_000_000)
        let drew = resolved.draw(in: context, path: CGPath(rect: huge, transform: nil), bounds: huge, style: FillStyle())
        #expect(drew)
        let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        #expect(Array(UnsafeBufferPointer(start: data, count: 4)) == Self.colors["R"])
    }

    @Test
    func aColorFillsThePath() throws {
        let blue = Color.Resolved(red: 0, green: 0, blue: 1, opacity: 1)
        let resolved = ImageResolvedPaint(
            image: nil, color: blue, size: CGSize(width: 1, height: 1), orientation: .up,
            sourceRect: CGRect(x: 0, y: 0, width: 1, height: 1), scale: 1
        )
        #expect(!resolved.isClear)
        let canvas = CGRect(x: 0, y: 0, width: 2, height: 2)
        let result = try #require(resolved.makeImage(
            path: CGPath(rect: canvas, transform: nil), bounds: canvas, size: canvas.size, scale: 1
        ))
        let context = try bitmap(width: 2, height: 2)
        context.draw(result, in: canvas)
        let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        #expect(Array(UnsafeBufferPointer(start: data, count: 4)) == Self.colors["B"])
    }

    @Test
    func keepsTheInterpolationOfTheImage() throws {
        let cgImage = try image(["RG"])
        let paint = ImagePaint(image: Image(decorative: cgImage, scale: 1).interpolation(.none))
        #expect(paint.resolvedPaint(in: EnvironmentValues()).interpolation == Image.Interpolation.none)
    }

    @Test
    func emptySourceRectDrawsNothing() throws {
        let empty = try paint(["RG"], sourceRect: CGRect(x: 0, y: 0, width: 0, height: 1))
        let resolved = empty.resolvedPaint(in: EnvironmentValues())
        #expect(resolved.isClear)
        let result = resolved.makeImage(
            path: CGPath(rect: CGRect(x: 0, y: 0, width: 2, height: 2), transform: nil),
            bounds: CGRect(x: 0, y: 0, width: 2, height: 2), size: CGSize(width: 2, height: 2), scale: 1
        )
        #expect(result == nil)
    }

    @Test
    func shapeStyleResolvesToAnImagePaint() throws {
        let cgImage = try image(["RG"])
        let style: ImagePaint = .image(Image(decorative: cgImage, scale: 2), scale: 3)
        #expect(style.sourceRect == CGRect(x: 0, y: 0, width: 1, height: 1))
        #expect(style.scale == 3)
        var shape = _ShapeStyle_Shape(operation: .resolveStyle(name: .foreground, levels: 0 ..< 1))
        style._apply(to: &shape)
        guard case let .paint(paint) = shape.stylePack[.foreground, 0].fill else {
            Issue.record("not a paint")
            return
        }
        let resolved = try #require(paint.as(type: ImageResolvedPaint.self))
        #expect(resolved.image === cgImage)
        #expect(resolved.size == CGSize(width: 1, height: 0.5))
    }
}
#endif
