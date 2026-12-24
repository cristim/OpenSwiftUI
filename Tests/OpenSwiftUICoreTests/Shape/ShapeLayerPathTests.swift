// Copyright (C) 2026 Lubos Dolezel

#if canImport(CoreGraphics)
import Foundation
@testable import OpenSwiftUICore
import Testing

struct ShapeLayerPathTests {
    @Test(arguments: [
        CGRect(x: 30, y: 10, width: 5, height: 5),
        CGRect(x: 30, y: 0, width: 5, height: 5),
        CGRect(x: 0, y: 10, width: 5, height: 5),
    ])
    func thePathMovesToTheOriginOfItsLayer(bounds: CGRect) {
        let path = ShapeLayerHelper.layerPath(Path(bounds), in: bounds)
        #expect(path.boundingRect == CGRect(x: 0, y: 0, width: 5, height: 5))
    }
}
#endif
