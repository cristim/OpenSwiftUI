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

    @Test
    func scrollMovesContentAndClamps() {
        let root = ScrollView {
            VStack(spacing: 0) {
                Color.red.frame(width: 100, height: 100)
                Color.blue.frame(width: 100, height: 100)
                Color.green.frame(width: 100, height: 100)
            }
        }
        let layer = CAHostingLayer(rootView: root)
        layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        layer._renderForTest(interval: 0)

        let center = CGPoint(x: 50, y: 50)
        let rgbAtCenter: () -> (UInt8, UInt8, UInt8) = {
            let context = CGContext(
                data: nil,
                width: 100,
                height: 100,
                bitsPerComponent: 8,
                bytesPerRow: 100 * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            layer.render(in: context)
            let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
            let idx = (50 * 100 + 50) * 4
            return (bytes[idx], bytes[idx + 1], bytes[idx + 2])
        }

        let initial = rgbAtCenter()
        #expect(initial.0 > 200 && initial.2 < 100)

        // Scroll outside viewport does not consume.
        #expect(layer.scroll(by: CGSize(width: 0, height: -50), at: CGPoint(x: 150, y: 50)) == false)
        // Scroll down 100pt reveals blue row.
        #expect(layer.scroll(by: CGSize(width: 0, height: -100), at: center) == true)
        layer._renderForTest(interval: 0.016)
        let scrolled = rgbAtCenter()
        #expect(scrolled.2 > 200 && scrolled.0 < 100)

        // Scroll down past end clamps to green row; further scroll returns false.
        #expect(layer.scroll(by: CGSize(width: 0, height: -500), at: center) == true)
        layer._renderForTest(interval: 0.016)
        let bottom = rgbAtCenter()
        #expect(bottom.1 > 150 && bottom.0 < 100)
        // Non-finite deltas or points are rejected without mutating the offset.
        #expect(layer.scroll(by: CGSize(width: 0, height: .nan), at: center) == false)
        #expect(layer.scroll(by: CGSize(width: 0, height: .infinity), at: center) == false)
        #expect(layer.scroll(by: CGSize(width: 0, height: -50), at: CGPoint(x: .nan, y: 50)) == false)
        #expect(layer.scroll(by: CGSize(width: 0, height: -50), at: center) == false)
    }

    @Test
    func scrollDisabledIgnoresScroll() {
        let root = ScrollView {
            Color.red.frame(width: 100, height: 300)
        }
        .scrollDisabled(true)
        let layer = CAHostingLayer(rootView: root)
        layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        layer._renderForTest(interval: 0)

        #expect(layer.scroll(by: CGSize(width: 0, height: -100), at: CGPoint(x: 50, y: 50)) == false)
    }

    @Test
    func scrollMovesTapHitArea() {
        var topTaps = 0
        var bottomTaps = 0
        let root = ScrollView {
            VStack(spacing: 0) {
                Color.red.frame(width: 100, height: 100).onTapGesture { topTaps += 1 }
                Color.blue.frame(width: 100, height: 100).onTapGesture { bottomTaps += 1 }
            }
        }
        let layer = CAHostingLayer(rootView: root)
        layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        layer._renderForTest(interval: 0)

        click(layer, at: CGPoint(x: 50, y: 50))
        #expect(topTaps == 1 && bottomTaps == 0)

        #expect(layer.scroll(by: CGSize(width: 0, height: -100), at: CGPoint(x: 50, y: 50)) == true)
        layer._renderForTest(interval: 0.016)
        click(layer, at: CGPoint(x: 50, y: 50))
        #expect(topTaps == 1 && bottomTaps == 1)
    }

    private func click<Content: View>(_ layer: CAHostingLayer<Content>, at location: CGPoint) {
        _ = layer.send(event: .mousePressed(button: .primary, location: location, instant: .now))
        _ = layer.send(event: .mouseLifted(button: .primary, location: location, instant: .now))
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    }
}
#endif
