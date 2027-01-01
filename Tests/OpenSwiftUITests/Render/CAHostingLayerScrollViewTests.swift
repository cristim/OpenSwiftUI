//
//  CAHostingLayerScrollViewTests.swift
//  OpenSwiftUITests

#if os(macOS)
import CoreGraphics
import OpenSwiftUI
@_spi(ForUIKitOnly)
@_spi(ForAppKitOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import QuartzCore
import Testing

@MainActor
@Suite(.tags(.aigc))
struct CAHostingLayerScrollViewTests {
    /// A CAHostingLayer has no platform view host, so the scroll view draws the start of its content itself.
    @Test
    func contentIsDrawnAndClipped() {
        let layer = CAHostingLayer(rootView: ScrollView { Color.red.frame(width: 100, height: 400) })
        layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        layer._renderForTest(interval: 0)

        let width = 200
        let height = 500
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        // Room above the layer, so that content which is not clipped would be counted.
        context.translateBy(x: 0, y: 200)
        layer.render(in: context)
        let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
        let drawn = (0 ..< width * height).count { bytes[$0 * 4 + 3] != 0 }
        #expect(drawn == 100 * 100)
    }
}
#endif
