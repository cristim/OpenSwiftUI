//
//  CAHostingLayerCancelTests.swift
//  OpenSwiftUITests

#if os(macOS)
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
struct CAHostingLayerCancelTests {
    private static let point = CGPoint(x: 50, y: 50)

    private final class Log {
        var taps = 0
        var ends = 0
        var holds = 0
        var pressed = false
    }

    @Test
    func cancelledPressIsNoTap() {
        let log = Log()
        let layer = hosted(Color.red.onTapGesture { log.taps += 1 })

        press(layer)
        cancel(layer)
        lift(layer)
        #expect(log.taps == 0)
        press(layer)
        lift(layer)
        #expect(log.taps == 1)
    }

    /// A button follows its press with a `GestureState`, which has to fall back.
    @Test
    func cancelledDragDoesNotEndAndResetsItsState() {
        struct Probe: View {
            var log: Log
            @GestureState private var pressed = false

            var body: some View {
                Color.red
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .updating($pressed) { _, pressed, _ in pressed = true }
                            .onEnded { _ in log.ends += 1 }
                    )
                    .onChange(of: pressed) { log.pressed = $0 }
            }
        }
        let log = Log()
        let layer = hosted(Probe(log: log))

        press(layer)
        #expect(log.pressed)
        cancel(layer)
        #expect(!log.pressed)
        #expect(log.ends == 0)
        press(layer)
        lift(layer)
        #expect(log.ends == 1)
    }

    /// The outer long press has its time, and waits only for the drag inside, a button's gesture, to fail.
    @Test
    func cancelledDragInALongPressViewRunsNeither() {
        let log = Log()
        let layer = hosted(
            Color.red
                .gesture(DragGesture(minimumDistance: 0).onEnded { _ in log.ends += 1 })
                .onLongPressGesture(minimumDuration: 0.5) { log.holds += 1 }
        )

        press(layer)
        spin(0.8)
        cancel(layer)
        spin(0.1)
        #expect(log.ends == 0)
        #expect(log.holds == 0)
    }

    /// Cancelled between the two gestures of a sequence: the next press is for the first again.
    @Test
    func cancelledSequenceStartsOver() {
        struct Probe: View {
            var log: Log
            @GestureState private var isSecond = false

            var body: some View {
                Color.red
                    .gesture(
                        LongPressGesture(minimumDuration: 0.5)
                            .sequenced(before: DragGesture(minimumDistance: 0))
                            .updating($isSecond) { value, isSecond, _ in
                                if case .second = value { isSecond = true }
                            }
                            .onEnded { _ in log.ends += 1 }
                    )
                    .onChange(of: isSecond) { log.pressed = $0 }
            }
        }
        let log = Log()
        let layer = hosted(Probe(log: log))

        press(layer)
        spin(0.8)
        layer._renderForTest(interval: 0)
        #expect(log.pressed)
        cancel(layer)
        #expect(!log.pressed)
        press(layer)
        #expect(!log.pressed)
        lift(layer)
        #expect(log.ends == 0)
    }

    /// A long press ends by a timer, without a lift.
    @Test
    func cancelledLongPressDoesNotFire() {
        let log = Log()
        let layer = hosted(Color.red.onLongPressGesture(minimumDuration: 0.5) { log.holds += 1 })

        press(layer)
        cancel(layer)
        spin(0.8)
        #expect(log.holds == 0)
        press(layer)
        spin(0.8)
        #expect(log.holds == 1)
        lift(layer)
    }

    private func hosted<Content: View>(_ content: Content) -> CAHostingLayer<Content> {
        let layer = CAHostingLayer(rootView: content)
        layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        layer._renderForTest(interval: 0)
        return layer
    }

    private func press<Content: View>(_ layer: CAHostingLayer<Content>) {
        _ = layer.send(event: .mousePressed(button: .primary, location: Self.point, instant: .now))
        spin(0.1)
        layer._renderForTest(interval: 0)
    }

    private func lift<Content: View>(_ layer: CAHostingLayer<Content>) {
        _ = layer.send(event: .mouseLifted(button: .primary, location: Self.point, instant: .now))
        spin(0.1)
        layer._renderForTest(interval: 0)
    }

    private func cancel<Content: View>(_ layer: CAHostingLayer<Content>) {
        layer.cancelMousePresses()
        spin(0.1)
        layer._renderForTest(interval: 0)
    }

    private func spin(_ seconds: Double) {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
    }
}
#endif
