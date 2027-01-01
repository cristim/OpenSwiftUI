//
//  CAHostingLayerPlatformViewTests.swift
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
import UniformTypeIdentifiers

@MainActor
@Suite(.tags(.aigc))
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

    /// The platform views behind modifiers draw nothing of their own, so they get no box.
    @Test
    func helperPlatformViewsDrawNothing() {
        let root = Color.clear
            .sheet(isPresented: .constant(false)) { EmptyView() }
            .onDrop(of: [UTType.plainText], isTargeted: nil) { _ in false }
        let layer = CAHostingLayer(rootView: root)
        layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        layer._renderForTest(interval: 0)
        #expect(drawnPixels(of: layer) == 0)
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
