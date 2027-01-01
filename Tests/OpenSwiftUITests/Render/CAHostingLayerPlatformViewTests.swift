//
//  CAHostingLayerPlatformViewTests.swift
//  OpenSwiftUITests

#if canImport(QuartzCore)
import CoreGraphics
@_spi(ForUIKitOnly)
@_spi(ForAppKitOnly)
import OpenSwiftUICore
import OpenSwiftUI
import QuartzCore
import Testing

@MainActor
struct CAHostingLayerPlatformViewTests {
    /// A CAHostingLayer has no platform view host: it draws an outlined box where the control would be.
    @Test
    func platformViewIsDrawnAsPlaceholder() {
        let layer = CAHostingLayer(rootView: slider(value: 0.2, width: 160))
        layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        layer._renderForTest(interval: 0)
        let first = drawnPixels(of: layer)
        #expect(first > 1000)

        layer.rootView = slider(value: 0.8, width: 80)
        layer._renderForTest(interval: 1)
        let second = drawnPixels(of: layer)
        #expect(second > 500)
        #expect(second < first)
    }

    private func slider(value: Double, width: CGFloat) -> AnyView {
        AnyView(Slider(value: .constant(value)).frame(width: width))
    }

    private func drawnPixels(of layer: CALayer) -> Int {
        let width = Int(layer.bounds.width)
        let height = Int(layer.bounds.height)
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        layer.render(in: context)
        let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
        return (0 ..< width * height).count { bytes[$0 * 4 + 3] != 0 }
    }
}
#endif
