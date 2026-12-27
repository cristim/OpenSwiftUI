// Copyright (C) 2026 Darling contributors

public import Foundation

/// Keyframes that can be evaluated at any point in time, without a view.
///
/// For example, a value that rises to 100 and falls back within a second:
///
///     let timeline = KeyframeTimeline(initialValue: 0.0) {
///         CubicKeyframe(100.0, duration: 0.3)
///         CubicKeyframe(0.0, duration: 0.7)
///     }
///     let value = timeline.value(time: 0.45)
///
/// When several tracks change the same property, the one declared last wins.
@available(OpenSwiftUI_v5_0, *)
public struct KeyframeTimeline<Value> {
    private var initialValue: Value
    private var content = _ResolvedKeyframes<Value>()

    /// Resolves the keyframes in `content` for a value that starts as
    /// `initialValue`.
    public init(
        initialValue: Value,
        @KeyframesBuilder<Value> content: () -> some Keyframes<Value>
    ) {
        self.init(initialValue: initialValue, initialVelocity: nil, content: content())
    }

    package init(initialValue: Value, initialVelocity: Value?, content: some Keyframes<Value>) {
        self.initialValue = initialValue
        content._resolve(into: &self.content, initialValue: initialValue, initialVelocity: initialVelocity)
    }

    /// The length of the longest track, in seconds.
    public var duration: TimeInterval {
        content.tracks.reduce(0) { max($0, $1.duration) }
    }

    /// The value after a fraction of the duration, where 1 is the end.
    public func value(progress: Double) -> Value {
        value(time: progress * duration)
    }

    /// The value after `time` seconds.
    ///
    /// Before the start and after the end, this is the value at the start and
    /// at the end.
    public func value(time: Double) -> Value {
        var value = initialValue
        for track in content.tracks {
            track.updateValue(&value, time)
        }
        return value
    }

    /// The change of the value per second at the given time, in the properties
    /// that have a track. The others keep the initial value.
    package func velocity(time: Double) -> Value {
        var velocity = initialValue
        for track in content.tracks {
            track.updateVelocity(&velocity, time)
        }
        return velocity
    }
}
