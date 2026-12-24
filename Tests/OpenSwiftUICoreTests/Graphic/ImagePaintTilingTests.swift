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
        (CGSize(width: 2, height: 2), CGRect(x: 0, y: 0, width: 1, height: 1), CGFloat(1e-12)),
    ])
    func nothingToDraw(imageSize: CGSize, sourceRect: CGRect, scale: CGFloat) {
        let tiling = ImagePaintTiling(
            imageSize: imageSize, sourceRect: sourceRect, scale: scale,
            origin: .zero, covering: CGRect(x: 0, y: 0, width: 10, height: 10)
        )
        #expect(tiling == nil)
    }
}
