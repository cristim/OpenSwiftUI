//
//  CAHostingLayerTimerTests.swift
//  OpenSwiftUITests

#if os(macOS)
import Foundation
import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@_spi(ForUIKitOnly)
@_spi(ForAppKitOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import QuartzCore
import Testing

@MainActor
@Suite(.tags(.aigc))
struct CAHostingLayerTimerTests {
    /// A self-updating view asks for its next update with a delay. A layout before it is due, which may
    /// replace the timer, must not lose the time that has passed, and no time may be counted twice.
    @Test
    func layoutMovesTheTimeWithTheClock() {
        let layer = CAHostingLayer(rootView: Color.red)
        let start = CACurrentMediaTime()
        layer.layoutSublayers()
        let before = layer.currentTimestamp.seconds

        layer.requestUpdate(after: 1.0)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        layer.layoutSublayers()
        layer.requestUpdate(after: 0.6)
        let first = layer.currentTimestamp.seconds - before
        #expect(first >= 0.4)

        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.8))
        layer.layoutSublayers()
        let second = layer.currentTimestamp.seconds - before
        #expect(second >= 1.2)
        #expect(second <= CACurrentMediaTime() - start + 0.1)
    }
}
#endif
