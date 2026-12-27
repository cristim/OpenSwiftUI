// Copyright (C) 2026 Darling contributors

import Numerics
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

// The expected values are the ones of macOS 26.7.3.
@Suite(.tags(.aigc))
struct KeyframeTimelineTests {
    private struct Sample {
        var time: Double
        var value: Double
        var velocity: Double

        init(_ time: Double, _ value: Double, _ velocity: Double) {
            self.time = time
            self.value = value
            self.velocity = velocity
        }
    }

    private struct Values {
        var x = 0.0
        var y = 100.0
    }

    private func expect(
        _ timeline: KeyframeTimeline<Double>,
        _ samples: [Sample],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        for sample in samples {
            let value = timeline.value(time: sample.time)
            let velocity = timeline.velocity(time: sample.time)
            #expect(value.isApproximatelyEqual(to: sample.value, absoluteTolerance: 1e-6), "value at \(sample.time)", sourceLocation: sourceLocation)
            #expect(velocity.isApproximatelyEqual(to: sample.velocity, absoluteTolerance: 1e-6), "velocity at \(sample.time)", sourceLocation: sourceLocation)
        }
    }

    // MARK: - Linear and move

    @Test
    func linearKeyframes() {
        let timeline = KeyframeTimeline(initialValue: 0.0) {
            LinearKeyframe(10.0, duration: 1)
            LinearKeyframe(0.0, duration: 2)
        }
        #expect(timeline.duration == 3)
        expect(timeline, [
            Sample(-0.5, 0, 0), Sample(0.25, 2.5, 10), Sample(1, 10, 10), Sample(1.5, 7.5, -5), Sample(3, 0, -5), Sample(3.5, 0, 0),
        ])
        #expect(timeline.value(progress: -1) == 0)
        #expect(timeline.value(progress: 0.5) == 7.5)
        #expect(timeline.value(progress: 2) == 0)
    }

    @Test
    func linearKeyframeWithTimingCurve() {
        let timeline = KeyframeTimeline(initialValue: 0.0) {
            LinearKeyframe(10.0, duration: 2, timingCurve: .circularEaseIn)
        }
        expect(timeline, [Sample(0.5, 0.317542, 1.290994), Sample(1, 1.339746, 2.886751), Sample(2.5, 10, 0)])
    }

    @Test
    func moveKeyframes() {
        let first = KeyframeTimeline(initialValue: 0.0) {
            MoveKeyframe(20.0)
            LinearKeyframe(30.0, duration: 1)
        }
        #expect(first.duration == 1)
        expect(first, [Sample(-0.5, 20, 0), Sample(0.25, 22.5, 10), Sample(1.25, 30, 0)])

        let last = KeyframeTimeline(initialValue: 0.0) {
            LinearKeyframe(30.0, duration: 1)
            MoveKeyframe(20.0)
        }
        #expect(last.duration == 1)
        expect(last, [Sample(0.5, 15, 30), Sample(1, 30, 30), Sample(1.25, 20, 0)])

        let only = KeyframeTimeline(initialValue: 5.0) { MoveKeyframe(20.0) }
        #expect(only.duration == 0)
        #expect(only.value(progress: 0) == 20)
    }

    @Test
    func keyframeWithoutDurationIsReachedAtOnce() {
        let timeline = KeyframeTimeline(initialValue: 0.0) {
            LinearKeyframe(10.0, duration: 0)
            LinearKeyframe(20.0, duration: 1)
        }
        #expect(timeline.duration == 1)
        expect(timeline, [Sample(0, 10, 0), Sample(0.25, 12.5, 10), Sample(1, 20, 10)])
    }

    // MARK: - Cubic

    @Test
    func cubicKeyframe() {
        expect(KeyframeTimeline(initialValue: 0.0) { CubicKeyframe(10.0, duration: 1) }, [
            Sample(0, 0, 0), Sample(0.25, 1.5625, 11.25), Sample(0.5, 5, 15), Sample(1, 10, 0), Sample(1.25, 10, 0),
        ])
        expect(KeyframeTimeline(initialValue: 0.0) { CubicKeyframe(10.0, duration: 1, startVelocity: 5.0) }, [
            Sample(0, 0, 5), Sample(0.25, 2.265625, 12.1875), Sample(1, 10, 0),
        ])
        expect(KeyframeTimeline(initialValue: 0.0) { CubicKeyframe(10.0, duration: 2, endVelocity: 5.0) }, [
            Sample(0, 0, 0), Sample(1, 3.75, 6.25), Sample(2, 10, 5),
        ])
    }

    @Test
    func adjacentCubicKeyframesAreACatmullRomSpline() {
        expect(KeyframeTimeline(initialValue: 0.0) {
            CubicKeyframe(10.0, duration: 1)
            CubicKeyframe(30.0, duration: 0.5)
            CubicKeyframe(-7.0, duration: 1.5)
        }, [
            Sample(0.5, 2.5, 10), Sample(1, 10, 20), Sample(1.25, 21.78125, 57.125),
            Sample(1.5, 30, -8.5), Sample(2, 18.518519, -32.888889), Sample(3, -7, 0),
        ])
    }

    @Test
    func velocityBetweenKeyframes() {
        // The end velocity of the previous segment.
        expect(KeyframeTimeline(initialValue: 0.0) {
            LinearKeyframe(10.0, duration: 1)
            CubicKeyframe(30.0, duration: 1)
        }, [Sample(1, 10, 10), Sample(1.25, 14.53125, 24.375), Sample(2, 30, 0)])
        expect(KeyframeTimeline(initialValue: 0.0) {
            SpringKeyframe(10.0, duration: 0.25)
            CubicKeyframe(30.0, duration: 1)
        }, [Sample(0.25, 8.210256, 17.060171), Sample(0.5, 14.013990, 27.712245), Sample(1.25, 30, 0)])
        // The velocity with which the next segment starts.
        expect(KeyframeTimeline(initialValue: 0.0) {
            CubicKeyframe(10.0, duration: 1)
            LinearKeyframe(30.0, duration: 2)
        }, [Sample(0.5, 3.75, 12.5), Sample(1, 10, 10), Sample(2, 20, 10)])
        expect(KeyframeTimeline(initialValue: 0.0) {
            CubicKeyframe(10.0, duration: 1)
            CubicKeyframe(30.0, duration: 1, startVelocity: 3.0)
        }, [Sample(1, 10, 3), Sample(1.25, 13.546875, 23.0625)])
        // A spring counts as long as the cubic keyframe before it.
        expect(KeyframeTimeline(initialValue: 0.0) {
            CubicKeyframe(10.0, duration: 0.7)
            SpringKeyframe(30.0, duration: 2.3)
        }, [Sample(0.5, 5.830904, 19.6793), Sample(0.7, 10, 21.428571), Sample(1, 27.948884, 20.474973)])
        // An explicit end velocity is taken over by a spring, not by the spline.
        expect(KeyframeTimeline(initialValue: 0.0) {
            CubicKeyframe(10.0, duration: 0.5, endVelocity: 3.0)
            SpringKeyframe(30.0, duration: 0.5)
        }, [Sample(0.5, 10, 3), Sample(0.7, 24.356915, 50.797929)])
        expect(KeyframeTimeline(initialValue: 0.0) {
            CubicKeyframe(10.0, duration: 1, endVelocity: 3.0)
            CubicKeyframe(30.0, duration: 1)
        }, [Sample(1, 10, 3), Sample(1.25, 15.234375, 25.3125)])
        // A move stops the motion.
        expect(KeyframeTimeline(initialValue: 0.0) {
            CubicKeyframe(10.0, duration: 1)
            MoveKeyframe(20.0)
            CubicKeyframe(30.0, duration: 1)
        }, [Sample(1, 10, 0), Sample(1.25, 21.5625, 11.25), Sample(2, 30, 0)])
    }

    @Test
    func initialVelocity() {
        expect(KeyframeTimeline(initialValue: 0.0, initialVelocity: 6.0, content: KeyframeTrack {
            CubicKeyframe(10.0, duration: 1)
        }), [Sample(0, 0, 6), Sample(0.25, 2.40625, 12.375)])
        expect(KeyframeTimeline(initialValue: 0.0, initialVelocity: 6.0, content: KeyframeTrack {
            SpringKeyframe(10.0, duration: 1)
        }), [Sample(0, 0, 6), Sample(0.25, 8.275076, 16.504891)])
        expect(KeyframeTimeline(initialValue: 0.0, initialVelocity: 6.0, content: KeyframeTrack {
            MoveKeyframe(5.0)
            CubicKeyframe(10.0, duration: 1)
        }), [Sample(0, 5, 0), Sample(0.25, 5.78125, 5.625)])
    }

    // MARK: - Spring

    @Test
    func springKeyframes() {
        // The value stays where the duration cuts the spring off.
        expect(KeyframeTimeline(initialValue: 0.0) {
            SpringKeyframe(10.0, duration: 0.25)
            SpringKeyframe(30.0, duration: 1)
        }, [Sample(0.25, 8.210256, 17.060171), Sample(0.5, 26.284502, 35.594816), Sample(3, 29.999029, 0)])
    }

    @Test
    func springDuration() {
        func duration(to: Double, _ spring: Spring = Spring(), startVelocity: Double? = nil) -> Double {
            KeyframeTimeline(initialValue: 0.0) {
                SpringKeyframe(to, spring: spring, startVelocity: startVelocity)
            }.duration
        }
        let bouncy = Spring(duration: 0.5, bounce: 0.3)
        #expect(duration(to: 10).isApproximatelyEqual(to: 1.2))
        #expect(duration(to: 1000).isApproximatelyEqual(to: 1.6))
        #expect(duration(to: 10, startVelocity: 300).isApproximatelyEqual(to: 1.2))
        #expect(duration(to: 10, bouncy).isApproximatelyEqual(to: 1.5682385182830316))
        #expect(duration(to: 1000, bouncy).isApproximatelyEqual(to: 2.0917639460540514))
        #expect(duration(to: 10, Spring(duration: 0.5, bounce: -0.3)).isApproximatelyEqual(to: 2.3))
        #expect(duration(to: 0, bouncy) == 0)
        #expect(duration(to: 10, Spring(duration: 0.5, bounce: 1)) == .infinity)
    }

    @Test
    func springBetweenAnimatableValues() {
        let spring = Spring(duration: 0.5, bounce: 0.3)
        func value(_ time: Double) -> Double {
            spring.value(fromValue: 3.0, toValue: 10.0, initialVelocity: 2.0, time: time)
        }
        func velocity(_ time: Double) -> Double {
            spring.velocity(fromValue: 3.0, toValue: 10.0, initialVelocity: 2.0, time: time)
        }
        #expect(value(0) == 3)
        #expect(value(0.1).isApproximatelyEqual(to: 6.035401932331736))
        #expect(value(0.4).isApproximatelyEqual(to: 10.272256337503427))
        #expect(velocity(0).isApproximatelyEqual(to: 2))
        #expect(velocity(0.1).isApproximatelyEqual(to: 39.834563545982284))
        #expect(velocity(0.4).isApproximatelyEqual(to: -1.6100368488842074))
    }

    // MARK: - Tracks

    @Test
    func tracksOfDifferentLengths() {
        let timeline = KeyframeTimeline(initialValue: Values()) {
            KeyframeTrack(\.x) { LinearKeyframe(10.0, duration: 1) }
            KeyframeTrack(\.y) { LinearKeyframe(0.0, duration: 2) }
        }
        #expect(timeline.duration == 2)
        #expect(timeline.value(time: 0.5).x == 5)
        #expect(timeline.value(time: 0.5).y == 75)
        #expect(timeline.value(time: 1.5).x == 10)
        #expect(timeline.value(time: 1.5).y == 25)
        #expect(timeline.value(progress: 0.5).x == 10)
        #expect(timeline.value(progress: 0.5).y == 50)
    }

    @Test
    func theLastTrackOfAPropertyWins() {
        let timeline = KeyframeTimeline(initialValue: Values()) {
            KeyframeTrack(\.x) { LinearKeyframe(10.0, duration: 1) }
            KeyframeTrack(\.x) { LinearKeyframe(-10.0, duration: 0.5) }
        }
        #expect(timeline.duration == 1)
        #expect(timeline.value(time: 0.25).x == -5)
        #expect(timeline.value(time: 1).x == -10)
        #expect(timeline.value(time: 1).y == 100)
    }

    // MARK: - Builders

    private struct BackAndForth: KeyframeTrackContent {
        var distance: Double

        var body: some KeyframeTrackContent<Double> {
            LinearKeyframe(distance, duration: 1)
            LinearKeyframe(0, duration: 1)
        }
    }

    private struct Diagonal: Keyframes {
        var body: some Keyframes<Values> {
            KeyframeTrack(\Values.x) { LinearKeyframe(10.0, duration: 1) }
            KeyframeTrack(\Values.y) { LinearKeyframe(0.0, duration: 2) }
        }
    }

    @Test
    func customContent() {
        let timeline = KeyframeTimeline(initialValue: 0.0) {
            BackAndForth(distance: 10)
            LinearKeyframe(5.0, duration: 0.5)
        }
        #expect(timeline.duration == 2.5)
        expect(timeline, [Sample(0.5, 5, 10), Sample(1.5, 5, -10), Sample(3, 5, 0)])

        let diagonal = KeyframeTimeline(initialValue: Values()) { Diagonal() }
        #expect(diagonal.duration == 2)
        #expect(diagonal.value(time: 1).x == 10)
        #expect(diagonal.value(time: 1).y == 50)
    }

    @Test(arguments: [(true, 1.0, 10.0), (false, 2.0, 20.0)])
    func conditionalContent(condition: Bool, duration: Double, end: Double) {
        let timeline = KeyframeTimeline(initialValue: 0.0) {
            if condition {
                LinearKeyframe(10.0, duration: 1)
            } else {
                LinearKeyframe(20.0, duration: 2)
            }
        }
        #expect(timeline.duration == duration)
        #expect(timeline.value(time: 3) == end)

        let track = KeyframeTimeline(initialValue: Values()) {
            KeyframeTrack(\.x) {
                if condition {
                    LinearKeyframe(10.0, duration: 1)
                } else {
                    LinearKeyframe(20.0, duration: 2)
                }
            }
        }
        #expect(track.duration == duration)
        #expect(track.value(time: 3).x == end)
    }

    @Test
    func repeatedAndEmptyContent() {
        let timeline = KeyframeTimeline(initialValue: 0.0) {
            for index in 1 ... 3 {
                LinearKeyframe(Double(index * index), duration: 0.5)
            }
        }
        #expect(timeline.duration == 1.5)
        expect(timeline, [Sample(0.7, 2.2, 6), Sample(1.25, 6.5, 10), Sample(2, 9, 0)])

        let empty = KeyframeTimeline(initialValue: 7.0) {}
        #expect(empty.duration == 0)
        #expect(empty.value(time: 1) == 7)
        #expect(empty.value(progress: 0.5) == 7)
        #expect(KeyframeTimeline(initialValue: Values()) {}.value(time: 1).y == 100)
    }
}
