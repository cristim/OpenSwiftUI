// Copyright (C) 2026 Darling contributors

import OpenAttributeGraphShims

// MARK: - View + keyframeAnimator

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Animates this view with keyframes that start over whenever they end.
    ///
    /// - Parameters:
    ///   - initialValue: The value to start with.
    ///   - repeating: `false` holds the animation at its first value.
    ///   - content: Applies a value to the view, for which it gets a
    ///     placeholder. Called for each frame of the animation: keep it cheap.
    ///   - keyframes: Makes the keyframes of a run from the value that it
    ///     starts with: `initialValue`, later the last value of the run before.
    nonisolated public func keyframeAnimator<Value>(
        initialValue: Value,
        repeating: Bool = true,
        @ViewBuilder content: @escaping @Sendable (PlaceholderContentView<Self>, Value) -> some View,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> some Keyframes<Value>
    ) -> some View {
        modifier(PlaceholderContentView<Self>.withPlaceholderContent { placeholder in
            KeyframeAnimator(
                initialValue: initialValue,
                repeating: repeating,
                content: { content(placeholder, $0) },
                keyframes: keyframes
            )
        })
    }

    /// Animates this view with keyframes that play once for each change of
    /// `trigger`.
    ///
    /// A change during a run replaces its keyframes. The new ones start from the
    /// value at that moment, and cubic and spring keyframes without a start
    /// velocity also keep its speed.
    ///
    /// - Parameters:
    ///   - initialValue: The value until the first change of `trigger`.
    ///   - trigger: The value whose changes start the animation.
    ///   - content: Applies a value to the view, for which it gets a
    ///     placeholder. Called for each frame of the animation: keep it cheap.
    ///   - keyframes: Makes the keyframes of a run from the value that it
    ///     starts with.
    nonisolated public func keyframeAnimator<Value>(
        initialValue: Value,
        trigger: some Equatable,
        @ViewBuilder content: @escaping @Sendable (PlaceholderContentView<Self>, Value) -> some View,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> some Keyframes<Value>
    ) -> some View {
        modifier(PlaceholderContentView<Self>.withPlaceholderContent { placeholder in
            KeyframeAnimator(
                initialValue: initialValue,
                trigger: trigger,
                content: { content(placeholder, $0) },
                keyframes: keyframes
            )
        })
    }
}

// MARK: - KeyframeAnimator

/// A view that makes its content from a value animated by keyframes.
///
/// The content is made anew for each frame of the animation: keep it cheap.
@available(OpenSwiftUI_v5_0, *)
public struct KeyframeAnimator<Value, KeyframePath, Content>: PrimitiveView, UnaryView
    where Value == KeyframePath.Value, KeyframePath: Keyframes, Content: View
{
    fileprivate var initialValue: Value
    fileprivate var playback: KeyframePlayback
    fileprivate var content: (Value) -> Content
    fileprivate var keyframes: (Value) -> KeyframePath

    /// Creates an animator whose keyframes start over whenever they end.
    ///
    /// - Parameters:
    ///   - initialValue: The value to start with.
    ///   - repeating: `false` holds the animation at its first value.
    ///   - content: Makes the view for a value.
    ///   - keyframes: Makes the keyframes of a run from the value that it
    ///     starts with: `initialValue`, later the last value of the run before.
    nonisolated public init(
        initialValue: Value,
        repeating: Bool = true,
        @ViewBuilder content: @escaping (Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> KeyframePath
    ) {
        self.initialValue = initialValue
        self.playback = .repeating(repeating)
        self.content = content
        self.keyframes = keyframes
    }

    /// Creates an animator whose keyframes play once for each change of
    /// `trigger`.
    ///
    /// - Parameters:
    ///   - initialValue: The value until the first change of `trigger`.
    ///   - trigger: The value whose changes start the animation.
    ///   - content: Makes the view for a value.
    ///   - keyframes: Makes the keyframes of a run from the value that it
    ///     starts with. During a run, that is the value at that moment.
    nonisolated public init(
        initialValue: Value,
        trigger: some Equatable,
        @ViewBuilder content: @escaping (Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> KeyframePath
    ) {
        self.initialValue = initialValue
        self.playback = .trigger(trigger)
        self.content = content
        self.keyframes = keyframes
    }

    nonisolated public static func _makeView(
        view: _GraphValue<Self>,
        inputs: _ViewInputs
    ) -> _ViewOutputs {
        let child = KeyframeAnimatorChild(view: view.value, phase: inputs.viewPhase, time: inputs.time)
        return Content.makeDebuggableView(view: _GraphValue(child), inputs: inputs)
    }
}

// MARK: - KeyframeAnimatorChild

private struct KeyframeAnimatorChild<KeyframePath, Content>: StatefulRule, AsyncAttribute
    where KeyframePath: Keyframes, Content: View
{
    @Attribute var view: KeyframeAnimator<KeyframePath.Value, KeyframePath, Content>
    @Attribute var phase: ViewPhase
    @Attribute var time: Time
    var resetSeed: UInt32 = 0
    var player: KeyframePlayer<KeyframePath>?

    init(
        view: Attribute<KeyframeAnimator<KeyframePath.Value, KeyframePath, Content>>,
        phase: Attribute<ViewPhase>,
        time: Attribute<Time>
    ) {
        _view = view
        _phase = phase
        _time = time
    }

    typealias Value = Content

    mutating func updateValue() {
        let (_, viewChanged) = $view.changedValue()
        if phase.resetSeed != resetSeed {
            resetSeed = phase.resetSeed
            player = nil
        }
        guard viewChanged || !hasValue || player?.isPlaying != false || AnyAttribute.currentWasModified else {
            return
        }
        value = $view.syncMainIfReferences { view in
            withObservation {
                var player = self.player ?? KeyframePlayer<KeyframePath>(initialValue: view.initialValue)
                player.update(playback: view.playback, time: time, keyframes: view.keyframes)
                self.player = player
                return view.content(player.value)
            }
        }
        if player?.isPlaying == true {
            CoreGlue.shared.nextUpdate(nextTime: time, interval: .zero, reason: nil)
        }
    }
}

// MARK: - KeyframePlayer

enum KeyframePlayback {
    case repeating(Bool)
    case trigger(any Equatable)
}

/// The value of a keyframe animator over time.
struct KeyframePlayer<KeyframePath> where KeyframePath: Keyframes {
    private let initialValue: KeyframePath.Value
    private(set) var value: KeyframePath.Value
    // The running keyframes, nil at rest.
    private var timeline: KeyframeTimeline<KeyframePath.Value>?
    private var startTime: Time = .zero
    // The clock stands still while nothing moves, so a run that starts from rest gets its start time
    // from the first frame after the one that starts it.
    private var isStarting = false
    private var trigger: (any Equatable)?

    init(initialValue: KeyframePath.Value) {
        self.initialValue = initialValue
        value = initialValue
    }

    var isPlaying: Bool { timeline != nil }

    /// Moves on to `time`, which is only evaluated if the value depends on it.
    mutating func update(
        playback: KeyframePlayback,
        time: @autoclosure () -> Time,
        keyframes: (KeyframePath.Value) -> KeyframePath
    ) {
        switch playback {
        case let .trigger(newTrigger):
            if isPlaying {
                advance(to: time())
            }
            if let trigger, !isEqual(trigger, newTrigger) {
                let time = time()
                isStarting = !isPlaying
                play(keyframes(value), velocity: timeline?.velocity(time: time - startTime), at: time)
                advance(to: time)
            }
            trigger = newTrigger
        case .repeating(true):
            let time = time()
            if let timeline {
                advance(to: time)
                guard !isPlaying else { return }
                play(keyframes(value), at: startTime + timeline.duration)
                // More than a whole run was missed: the view was not updated for a while.
                if time - startTime >= self.timeline!.duration {
                    startTime = time
                }
            } else {
                value = initialValue
                isStarting = true
                play(keyframes(value), at: time)
            }
            advance(to: time)
        case .repeating(false):
            timeline = nil
            value = KeyframeTimeline(
                initialValue: initialValue,
                initialVelocity: nil,
                content: keyframes(initialValue)
            ).value(time: 0)
        }
    }

    private mutating func play(_ keyframes: KeyframePath, velocity: KeyframePath.Value? = nil, at time: Time) {
        timeline = KeyframeTimeline(initialValue: value, initialVelocity: velocity, content: keyframes)
        startTime = time
    }

    private mutating func advance(to time: Time) {
        guard let timeline else { return }
        if isStarting, time > startTime {
            startTime = time
            isStarting = false
        }
        let elapsed = time - startTime
        if elapsed < timeline.duration {
            value = timeline.value(time: elapsed)
        } else {
            value = timeline.value(time: .infinity)
            self.timeline = nil
        }
    }
}

private func isEqual<T>(_ lhs: T, _ rhs: any Equatable) -> Bool where T: Equatable {
    lhs == rhs as? T
}
