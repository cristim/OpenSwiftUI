//
//  CAHostingLayerScrollViewTests.swift
//  OpenSwiftUITests

#if os(macOS)
import CoreGraphics
import Foundation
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

    @Test
    func contentBeyondTheViewportGetsNoEvents() {
        var taps = 0
        let root = VStack(spacing: 0) {
            ScrollView {
                Color.red.frame(width: 200, height: 400).onTapGesture { taps += 1 }
            }
            .frame(height: 100)
            Color.clear.frame(height: 100)
        }
        let layer = CAHostingLayer(rootView: root)
        layer.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
        layer._renderForTest(interval: 0)

        click(layer, at: CGPoint(x: 100, y: 150))
        #expect(taps == 0)
        click(layer, at: CGPoint(x: 100, y: 50))
        #expect(taps == 1)
    }

    /// The container is the whole layer.
    @Test
    func containerRelativeFrameFollowsTheLayer() {
        let layer = CAHostingLayer(rootView: Color.red.containerRelativeFrame([.horizontal, .vertical]))
        for size in [CGSize(width: 200, height: 100), CGSize(width: 150, height: 80)] {
            layer.frame = CGRect(origin: .zero, size: size)
            layer._renderForTest(interval: 0)
            let context = CGContext(
                data: nil,
                width: 200,
                height: 100,
                bitsPerComponent: 8,
                bytesPerRow: 200 * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            layer.render(in: context)
            let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
            let drawn = (0 ..< 200 * 100).count { bytes[$0 * 4 + 3] != 0 }
            #expect(drawn == Int(size.width * size.height))
        }
    }

    /// A list is a scroll view with its rows in it.
    @Test
    func listDrawsItsRows() {
        let layer = CAHostingLayer(rootView: List { Color.red.frame(width: 100, height: 20) })
        layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        layer._renderForTest(interval: 0)

        let context = CGContext(
            data: nil,
            width: 200,
            height: 100,
            bitsPerComponent: 8,
            bytesPerRow: 200 * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        layer.render(in: context)
        let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
        // Red only: a grey placeholder box would be drawn too.
        let red = (0 ..< 200 * 100).count { bytes[$0 * 4] > 200 && bytes[$0 * 4 + 1] < 100 }
        #expect(red > 1000)
    }

    private func click<Content: View>(_ layer: CAHostingLayer<Content>, at location: CGPoint) {
        _ = layer.send(event: .mousePressed(button: .primary, location: location, instant: .now))
        _ = layer.send(event: .mouseLifted(button: .primary, location: location, instant: .now))
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    }
}
#endif
