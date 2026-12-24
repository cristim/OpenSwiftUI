// Copyright (C) 2026 Lubos Dolezel

import Foundation
import OpenSwiftUICore
import Testing

struct ImagePaintTilingTests {
    private let unit = CGRect(x: 0, y: 0, width: 1, height: 1)

    @Test
    func gridIsAnchoredAtTheOriginAndCoversTheArea() throws {
        let tiling = try #require(ImagePaintTiling(
            imageSize: CGSize(width: 4, height: 2), sourceRect: unit, scale: 1,
            origin: CGPoint(x: 10, y: 20), covering: CGRect(x: 7, y: 20, width: 13, height: 5)
        ))
        #expect(tiling.tile == CGSize(width: 4, height: 2))
        #expect(tiling.columns == -1 ..< 3)
        #expect(tiling.rows == 0 ..< 3)
        #expect(tiling.tileRect(column: -1, row: 2) == CGRect(x: 6, y: 24, width: 4, height: 2))
    }

    @Test
    func sourceRectAndScaleSizeTheTileAndPlaceTheImage() throws {
        let tiling = try #require(ImagePaintTiling(
            imageSize: CGSize(width: 8, height: 4), sourceRect: CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25),
            scale: 3, origin: .zero, covering: CGRect(x: 0, y: 0, width: 24, height: 6)
        ))
        #expect(tiling.tile == CGSize(width: 12, height: 3))
        #expect(tiling.image == CGRect(x: -6, y: -6, width: 24, height: 12))
        #expect(tiling.columns == 0 ..< 2)
        #expect(tiling.rows == 0 ..< 2)
    }

    @Test(arguments: [
        (CGSize.zero, CGRect(x: 0, y: 0, width: 1, height: 1), CGFloat(1)),
        (CGSize(width: 2, height: 2), CGRect(x: 0, y: 0, width: 0, height: 1), CGFloat(1)),
        (CGSize(width: 2, height: 2), CGRect(x: 0, y: 0, width: 1, height: 1), CGFloat(0)),
        (CGSize(width: 2, height: 2), CGRect(x: 0, y: 0, width: 1, height: 1), CGFloat(-1)),
        (CGSize(width: 2, height: 2), CGRect(x: 0, y: 0, width: 1, height: 1), CGFloat.infinity),
    ])
    func nothingToDraw(imageSize: CGSize, sourceRect: CGRect, scale: CGFloat) {
        let tiling = ImagePaintTiling(
            imageSize: imageSize, sourceRect: sourceRect, scale: scale,
            origin: .zero, covering: CGRect(x: 0, y: 0, width: 10, height: 10)
        )
        #expect(tiling == nil)
    }

    @Test
    func aTileIsAtLeastADevicePixel() throws {
        let tiling = try #require(ImagePaintTiling(
            imageSize: CGSize(width: 2, height: 4), sourceRect: unit, scale: 1e-6,
            origin: .zero, covering: CGRect(x: 0, y: 0, width: 10, height: 10),
            minimumTile: CGSize(width: 0.5, height: 0.5)
        ))
        #expect(tiling.tile == CGSize(width: 0.5, height: 0.5))
        #expect(abs(tiling.image.width - 0.5) < 1e-9)
        #expect(abs(tiling.image.height - 0.5) < 1e-9)
        #expect(tiling.columns == 0 ..< 20)
    }

    @Test
    func fewTilesAreDrawnOneByOne() throws {
        let tiling = try #require(ImagePaintTiling(
            imageSize: CGSize(width: 10, height: 10), sourceRect: unit, scale: 1,
            origin: .zero, covering: CGRect(x: 0, y: 0, width: 640, height: 640)
        ))
        #expect(tiling.block(pixelScale: CGSize(width: 1, height: 1)) == nil)
    }

    @Test
    func manySmallTilesAreDrawnAsBlocksOfWholeTiles() throws {
        let tiling = try #require(ImagePaintTiling(
            imageSize: CGSize(width: 1, height: 1), sourceRect: unit, scale: 1,
            origin: .zero, covering: CGRect(x: -3, y: 0, width: 1443, height: 900)
        ))
        let block = try #require(tiling.block(pixelScale: CGSize(width: 2, height: 2)))
        #expect(block.tileWidth == 2)
        #expect(block.across == 512)
        #expect(block.down == 512)
        #expect(block.grid.tile == CGSize(width: 512, height: 512))
        #expect(block.grid.columns == -1 ..< 3)
        #expect(block.grid.rows == 0 ..< 2)
    }

    @Test
    func aTileOverTheBitmapSizeIsDrawnDirectly() throws {
        let tiling = try #require(ImagePaintTiling(
            imageSize: CGSize(width: 1, height: 800), sourceRect: unit, scale: 1,
            origin: .zero, covering: CGRect(x: 0, y: 0, width: 5000, height: 800)
        ))
        #expect(tiling.block(pixelScale: CGSize(width: 2, height: 2)) == nil)
    }

    @Test(arguments: [CGFloat(1.3), 2.7, 10.5])
    func neighbouringTilesMeetOnWholePixels(length: CGFloat) throws {
        let tiling = try #require(ImagePaintTiling(
            imageSize: CGSize(width: length, height: length), sourceRect: unit, scale: 1,
            origin: CGPoint(x: 0.4, y: 0.4), covering: CGRect(x: 0, y: 0, width: 100, height: 100)
        ))
        let axis = ImagePaintTiling.DeviceAxis(scale: 1, offset: 0)
        for column in tiling.columns.dropLast() {
            let left = tiling.tileRect(column: column, row: 0, x: axis, y: axis)
            let right = tiling.tileRect(column: column + 1, row: 0, x: axis, y: axis)
            #expect(left.maxX == right.minX)
            #expect(left.minX == left.minX.rounded())
        }
    }
}
