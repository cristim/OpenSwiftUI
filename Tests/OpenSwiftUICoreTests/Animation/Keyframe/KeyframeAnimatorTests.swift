// Copyright (C) 2026 Darling contributors

@_spi(ForOpenSwiftUIOnly) @testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct KeyframeAnimatorTests {
    private typealias Path = KeyframeTrack<Double, Double, LinearKeyframe<Double>>

    private func path(to value: Double) -> Path {
        KeyframeTrack { LinearKeyframe(value, duration: 1) }
    }

    @Test
    func theTriggerPlaysTheKeyframesOnce() {
        var player = KeyframePlayer<Path>(initialValue: 5)
        var arguments: [Double] = []
        func update(_ trigger: Int, at time: Double) {
            player.update(playback: .trigger(trigger), time: Time(seconds: time)) {
                arguments.append($0)
                return path(to: $0 + 10)
            }
        }
        update(0, at: 100)
        #expect(player.value == 5)
        #expect(!player.isPlaying)

        // The clock did not advance at rest: the run starts with the next frame.
        update(1, at: 100)
        #expect(player.value == 5)
        #expect(player.isPlaying)
        update(1, at: 200)
        #expect(player.value == 5)
        update(1, at: 200.5)
        #expect(player.value == 10)
        update(1, at: 201)
        #expect(player.value == 15)
        #expect(!player.isPlaying)

        // The end value is the initial value of the next run.
        update(2, at: 201)
        update(2, at: 301)
        update(2, at: 301.5)
        #expect(player.value == 20)
        #expect(arguments == [5, 15])
    }

    @Test
    func theTimeIsNotReadAtRest() {
        var player = KeyframePlayer<Path>(initialValue: 5)
        var reads = 0
        func time() -> Time {
            reads += 1
            return .zero
        }
        player.update(playback: .trigger(0), time: time()) { _ in path(to: 1) }
        player.update(playback: .trigger(0), time: time()) { _ in path(to: 1) }
        #expect(reads == 0)
    }

    @Test
    func triggersAreComparedByValue() {
        var player = KeyframePlayer<Path>(initialValue: 0)
        func update(_ trigger: any Equatable) {
            player.update(playback: .trigger(trigger), time: .zero) { _ in path(to: 1) }
        }
        update(Int?.none as any Equatable)
        update(Int?.none as any Equatable)
        #expect(!player.isPlaying)
        update(Int?.some(1) as any Equatable)
        #expect(player.isPlaying)
    }

    @Test
    func anInterruptedRunKeepsItsValueAndVelocity() {
        typealias Path = KeyframeTrack<Double, Double, CubicKeyframe<Double>>
        var player = KeyframePlayer<Path>(initialValue: 0)
        var arguments: [Double] = []
        func update(_ trigger: Int, at time: Double) {
            player.update(playback: .trigger(trigger), time: Time(seconds: time)) { value in
                arguments.append(value)
                return KeyframeTrack { CubicKeyframe(value == 0 ? 10 : 5, duration: 1) }
            }
        }
        update(0, at: 0)
        update(1, at: 0)
        update(1, at: 1)
        update(1, at: 1.5)
        #expect(player.value == 5)
        // Halfway the velocity is 15 per second, which carries the value past the target of 5.
        update(2, at: 1.5)
        #expect(player.value == 5)
        update(2, at: 1.75)
        #expect(player.value == 7.109375)
        update(2, at: 2.5)
        #expect(player.value == 5)
        #expect(!player.isPlaying)
        #expect(arguments == [0, 5])
    }

    @Test
    func aTriggerThatChangesOnEveryFrameDoesNotStopTheMotion() {
        var player = KeyframePlayer<Path>(initialValue: 0)
        for frame in 0 ... 4 {
            player.update(playback: .trigger(frame), time: Time(seconds: Double(frame) / 4)) { _ in path(to: 16) }
        }
        #expect(player.value == 7)
    }

    @Test
    func repeatingKeyframesStartFromThePreviousEnd() {
        var player = KeyframePlayer<Path>(initialValue: 0)
        var arguments: [Double] = []
        func update(at time: Double) {
            player.update(playback: .repeating(true), time: Time(seconds: time)) {
                arguments.append($0)
                return path(to: $0 == 0 ? 8 : 0)
            }
        }
        update(at: 9)
        update(at: 10)
        #expect(player.value == 0)
        update(at: 10.5)
        #expect(player.value == 4)
        update(at: 11.25)
        #expect(player.value == 6)
        update(at: 12.5)
        #expect(player.value == 4)
        #expect(arguments == [0, 8, 0])

        // After a long gap a run starts over instead of being skipped.
        update(at: 100)
        #expect(player.value == 8)
        #expect(player.isPlaying)
    }

    @Test
    func keyframesThatDoNotRepeatShowTheirBeginning() {
        typealias Path = KeyframeTrack<Double, Double, MergedKeyframeTrackContent<MoveKeyframe<Double>, LinearKeyframe<Double>>>
        var player = KeyframePlayer<Path>(initialValue: 0)
        var arguments: [Double] = []
        func update(_ repeating: Bool, at time: Double) {
            player.update(playback: .repeating(repeating), time: Time(seconds: time)) {
                arguments.append($0)
                return KeyframeTrack { MergedKeyframeTrackContent(first: MoveKeyframe(20), second: LinearKeyframe(30, duration: 1)) }
            }
        }
        update(false, at: 0)
        #expect(player.value == 20)
        #expect(!player.isPlaying)
        update(true, at: 4)
        update(true, at: 5)
        update(true, at: 5.5)
        #expect(player.value == 25)
        update(false, at: 5.75)
        #expect(player.value == 20)
        #expect(!player.isPlaying)
        #expect(arguments == [0, 0, 0])
    }

    @Test
    func keyframesWithoutADurationEndAtOnce() {
        typealias Path = KeyframeTrack<Double, Double, MoveKeyframe<Double>>
        for playback in [[KeyframePlayback.repeating(true)], [.trigger(0), .trigger(1)]] {
            var player = KeyframePlayer<Path>(initialValue: 0)
            for playback in playback {
                player.update(playback: playback, time: .zero) { _ in KeyframeTrack { MoveKeyframe(20) } }
            }
            #expect(player.value == 20)
            #expect(!player.isPlaying)
        }
    }
}
