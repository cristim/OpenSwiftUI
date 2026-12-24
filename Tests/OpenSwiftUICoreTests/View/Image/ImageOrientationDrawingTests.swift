// Copyright (C) 2026 Lubos Dolezel

#if canImport(CoreGraphics)
import CoreGraphics
import OpenSwiftUICore
import Testing

struct ImageOrientationDrawingTests {
    /// Every orientation must put the whole bitmap onto the view, here 2 wide and 4 tall.
    @Test(arguments: Image.Orientation.allCases)
    func theBitmapCoversTheView(orientation: Image.Orientation) {
        let view = CGSize(width: 2, height: 4)
        let drawing = orientation.drawing(in: view)
        let turned = [Image.Orientation.left, .leftMirrored, .right, .rightMirrored].contains(orientation)
        #expect(drawing.bitmapSize == (turned ? CGSize(width: 4, height: 2) : view))
        #expect(CGRect(origin: .zero, size: drawing.bitmapSize).applying(drawing.transform) == CGRect(origin: .zero, size: view))
    }
}
#endif
