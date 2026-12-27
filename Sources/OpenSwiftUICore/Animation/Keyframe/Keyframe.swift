// Copyright (C) 2026 Darling contributors

public import Foundation

// MARK: - CubicKeyframe

/// Moves to a value along a cubic curve.
///
/// A velocity that isn't given is chosen so that the motion has no kinks: a
/// row of cubic keyframes is a Catmull-Rom spline, and next to a keyframe of
/// another kind the curve continues with the velocity of that one.
@available(OpenSwiftUI_v5_0, *)
public struct CubicKeyframe<Value>: KeyframeTrackContent where Value: Animatable {
    var to: Value
    var duration: TimeInterval
    var startVelocity: Value?
    var endVelocity: Value?

    /// Creates a cubic keyframe.
    ///
    /// - Parameters:
    ///   - to: The value to reach.
    ///   - duration: How many seconds it takes to get there.
    ///   - startVelocity: The change per second when leaving the previous
    ///     value. If `nil`, the motion continues smoothly.
    ///   - endVelocity: The change per second on arrival. If `nil`, the motion
    ///     continues smoothly.
    public init(
        _ to: Value,
        duration: TimeInterval,
        startVelocity: Value? = nil,
        endVelocity: Value? = nil
    ) {
        self.to = to
        self.duration = duration
        self.startVelocity = startVelocity
        self.endVelocity = endVelocity
    }

    public var body: CubicKeyframe { self }

    public func _resolve(into content: inout _ResolvedKeyframeTrackContent<Value>) {
        content.keyframes.append(.cubic(
            to: to.animatableData,
            duration: duration,
            startVelocity: startVelocity?.animatableData,
            endVelocity: endVelocity?.animatableData
        ))
    }
}

// MARK: - LinearKeyframe

/// Moves to a value in a straight line, at a speed that a timing curve can vary.
@available(OpenSwiftUI_v5_0, *)
public struct LinearKeyframe<Value>: KeyframeTrackContent where Value: Animatable {
    var to: Value
    var duration: TimeInterval
    var timingCurve: UnitCurve

    /// Creates a linear keyframe.
    ///
    /// - Parameters:
    ///   - to: The value to reach.
    ///   - duration: How many seconds it takes to get there.
    ///   - timingCurve: Maps the elapsed part of the duration to the covered
    ///     part of the distance.
    public init(_ to: Value, duration: TimeInterval, timingCurve: UnitCurve = .linear) {
        self.to = to
        self.duration = duration
        self.timingCurve = timingCurve
    }

    public var body: LinearKeyframe { self }

    public func _resolve(into content: inout _ResolvedKeyframeTrackContent<Value>) {
        content.keyframes.append(.linear(to: to.animatableData, duration: duration, timingCurve: timingCurve))
    }
}

// MARK: - SpringKeyframe

/// Moves to a value like a spring that is attached to it.
@available(OpenSwiftUI_v5_0, *)
public struct SpringKeyframe<Value>: KeyframeTrackContent where Value: Animatable {
    var to: Value
    var duration: TimeInterval?
    var spring: Spring
    var startVelocity: Value?

    /// Creates a spring keyframe.
    ///
    /// - Parameters:
    ///   - to: The value that the spring pulls towards.
    ///   - duration: After how many seconds the next keyframe takes over. If
    ///     `nil`, this happens once the spring has come to rest.
    ///   - spring: The physical properties of the motion.
    ///   - startVelocity: The change per second when leaving the previous
    ///     value. If `nil`, the motion continues smoothly.
    public init(
        _ to: Value,
        duration: TimeInterval? = nil,
        spring: Spring = Spring(),
        startVelocity: Value? = nil
    ) {
        self.to = to
        self.duration = duration
        self.spring = spring
        self.startVelocity = startVelocity
    }

    public var body: SpringKeyframe { self }

    public func _resolve(into content: inout _ResolvedKeyframeTrackContent<Value>) {
        content.keyframes.append(.spring(
            to: to.animatableData,
            duration: duration,
            spring: spring,
            startVelocity: startVelocity?.animatableData
        ))
    }
}

// MARK: - MoveKeyframe

/// Jumps to a value without taking any time.
@available(OpenSwiftUI_v5_0, *)
public struct MoveKeyframe<Value>: KeyframeTrackContent where Value: Animatable {
    var to: Value

    /// Creates a keyframe that jumps to the value `to`.
    public init(_ to: Value) {
        self.to = to
    }

    public var body: MoveKeyframe { self }

    public func _resolve(into content: inout _ResolvedKeyframeTrackContent<Value>) {
        content.keyframes.append(.move(to: to.animatableData))
    }
}
