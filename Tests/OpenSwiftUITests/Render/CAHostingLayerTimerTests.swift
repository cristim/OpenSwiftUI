//
//  CAHostingLayerTimerTests.swift
//  OpenSwiftUITests

#if os(macOS)
import Foundation
import OpenSwiftUI
@_spi(ForUIKitOnly)
@_spi(ForAppKitOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct CAHostingLayerTimerTests {
    /// A self-updating view asks for its next update with a delay, so the timer has to move the time on.
    @Test
    func timerAdvancesTheTimestamp() {
        let layer = CAHostingLayer(rootView: Color.red)
        let before = layer.currentTimestamp
        layer.requestUpdate(after: 0.3)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.6))
        #expect(layer.currentTimestamp.seconds - before.seconds >= 0.3)
    }
}
#endif
