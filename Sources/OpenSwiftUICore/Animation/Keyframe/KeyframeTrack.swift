// Copyright (C) 2026 Darling contributors

// MARK: - KeyframeTrack

/// Keyframes that follow each other and animate one property of `Root`, or all
/// of it.
@available(OpenSwiftUI_v5_0, *)
public struct KeyframeTrack<Root, Value, Content>: PrimitiveKeyframes
    where Value == Content.Value, Content: KeyframeTrackContent
{
    var keyPath: WritableKeyPath<Root, Value>
    var content: Content

    /// Makes a track for the root value itself.
    ///
    /// - Parameter content: The keyframes, from first to last.
    public init(
        @KeyframeTrackContentBuilder<Root> content: () -> Content
    ) where Root == Value {
        self.init(\.self, content: content)
    }

    /// Makes a track for one property.
    ///
    /// - Parameters:
    ///   - keyPath: Where the root value stores the property.
    ///   - content: The keyframes, from first to last.
    public init(
        _ keyPath: WritableKeyPath<Root, Value>,
        @KeyframeTrackContentBuilder<Value> content: () -> Content
    ) {
        self.keyPath = keyPath
        self.content = content()
    }

    public func _resolve(
        into keyframes: inout _ResolvedKeyframes<Root>,
        initialValue: Root,
        initialVelocity: Root?
    ) {
        var resolved = _ResolvedKeyframeTrackContent<Value>()
        content._resolve(into: &resolved)
        let curve = KeyframeCurve(
            keyframes: resolved.keyframes,
            initialValue: initialValue[keyPath: keyPath].animatableData,
            initialVelocity: initialVelocity?[keyPath: keyPath].animatableData ?? .zero
        )
        keyframes.tracks.append(.init(
            duration: curve.duration,
            updateValue: { [keyPath] in $0[keyPath: keyPath].animatableData = curve.value(at: $1) },
            updateVelocity: { [keyPath] in $0[keyPath: keyPath].animatableData = curve.velocity(at: $1) }
        ))
    }
}

// MARK: - ResolvedKeyframe

enum ResolvedKeyframe<Data> where Data: VectorArithmetic {
    case cubic(to: Data, duration: Double, startVelocity: Data?, endVelocity: Data?)
    case linear(to: Data, duration: Double, timingCurve: UnitCurve)
    case spring(to: Data, duration: Double?, spring: Spring, startVelocity: Data?)
    case move(to: Data)
}

// MARK: - KeyframeCurve

/// The curve through the keyframes of one track.
struct KeyframeCurve<Data> where Data: VectorArithmetic {
    private var segments: [Segment] = []
    private var endValue: Data

    var duration: Double { segments.last?.end ?? 0 }

    init(keyframes: [ResolvedKeyframe<Data>], initialValue: Data, initialVelocity: Data) {
        // The value and the velocity at which the next keyframe starts.
        var value = initialValue
        var velocity = initialVelocity
        for (index, keyframe) in keyframes.enumerated() {
            var segment = Segment(start: segments.last?.end ?? 0, from: value, startVelocity: velocity)
            switch keyframe {
            case let .move(to):
                value = to
                velocity = .zero
                continue
            case let .linear(to, duration, timingCurve):
                segment.to = to
                segment.duration = duration
                segment.interpolation = .linear(timingCurve)
                value = to
                velocity = segment.velocity(at: duration)
            case let .spring(to, duration, spring, startVelocity):
                segment.to = to
                segment.startVelocity = startVelocity ?? velocity
                // QUIRK: the settling duration is the one of this segment's distance and start velocity
                // with an epsilon of 0.0001, not `Spring.settlingDuration`, and the next keyframe starts
                // at the value that the spring has reached by then. Not documented.
                // Evidence: black-box observation on macOS 26.7.3.
                // Test: KeyframeTimelineTests.springDuration
                segment.duration = duration ?? spring.settlingDuration(
                    target: to - value,
                    initialVelocity: segment.startVelocity,
                    epsilon: 0.0001
                )
                segment.interpolation = .spring(spring)
                value = segment.value(at: segment.duration)
                velocity = segment.velocity(at: segment.duration)
            case let .cubic(to, duration, startVelocity, endVelocity):
                segment.to = to
                segment.duration = duration
                segment.startVelocity = startVelocity ?? velocity
                let next = index + 1 < keyframes.count ? keyframes[index + 1] : nil
                let smoothVelocity = Self.smoothVelocity(from: value, to: to, duration: duration, next: next)
                let segmentEndVelocity = endVelocity ?? next?.startVelocity ?? smoothVelocity
                segment.interpolation = .cubic(endVelocity: segmentEndVelocity)
                value = to
                // The spline tangent of a cubic keyframe does not depend on the end velocity that the
                // previous one asks for.
                velocity = if case .cubic = next { smoothVelocity } else { segmentEndVelocity }
            }
            segments.append(segment)
        }
        endValue = value
    }

    func value(at time: Double) -> Data {
        guard let segment = segments.first(where: { time <= $0.end }) else {
            return endValue
        }
        return segment.value(at: max(time - segment.start, 0))
    }

    /// The change of the value per second, which is zero outside of the duration.
    func velocity(at time: Double) -> Data {
        guard time >= 0, let segment = segments.first(where: { time <= $0.end }) else {
            return .zero
        }
        return segment.velocity(at: time - segment.start)
    }

    /// The velocity at the end of a cubic keyframe that continues in `next`.
    private static func smoothVelocity(
        from: Data,
        to: Data,
        duration: Double,
        next: ResolvedKeyframe<Data>?
    ) -> Data {
        switch next {
        case nil, .move:
            return .zero
        case let .linear(nextTo, nextDuration, timingCurve):
            var segment = Segment(start: 0, from: to, startVelocity: .zero)
            segment.to = nextTo
            segment.duration = nextDuration
            segment.interpolation = .linear(timingCurve)
            return segment.velocity(at: 0)
        case let .cubic(nextTo, nextDuration, _, _):
            return tangent(from: from, to: nextTo, duration, nextDuration)
        case let .spring(nextTo, _, _, _):
            // QUIRK: the tangent towards a spring does not depend on the duration of the spring.
            // Not documented. Evidence: black-box observation on macOS 26.7.3.
            // Test: KeyframeTimelineTests.velocityBetweenKeyframes
            return tangent(from: from, to: nextTo, duration, 0)
        }
    }

    /// The Catmull-Rom tangent at the point between two segments. A segment without a duration counts as
    /// long as the other one.
    private static func tangent(from: Data, to: Data, _ first: Double, _ second: Double) -> Data {
        let duration = (first > 0 ? first : second) + (second > 0 ? second : first)
        return duration > 0 ? (to - from).scaled(by: 1 / duration) : .zero
    }
}

extension ResolvedKeyframe {
    fileprivate var startVelocity: Data? {
        switch self {
        case let .cubic(_, _, startVelocity, _), let .spring(_, _, _, startVelocity): startVelocity
        case .linear, .move: nil
        }
    }
}

// MARK: - KeyframeCurve.Segment

extension KeyframeCurve {
    private struct Segment {
        enum Interpolation {
            case linear(UnitCurve)
            case cubic(endVelocity: Data)
            case spring(Spring)
        }

        var start: Double
        var duration: Double = 0
        var from: Data
        var to: Data
        var startVelocity: Data
        var interpolation: Interpolation = .linear(.linear)

        init(start: Double, from: Data, startVelocity: Data) {
            self.start = start
            self.from = from
            self.to = from
            self.startVelocity = startVelocity
        }

        var end: Double { start + duration }

        private func progress(at time: Double) -> Double {
            duration > 0 ? min(time / duration, 1) : 1
        }

        func value(at time: Double) -> Data {
            let distance = to - from
            switch interpolation {
            case let .linear(curve):
                return from + distance.scaled(by: curve.value(at: progress(at: time)))
            case let .cubic(endVelocity):
                let t = progress(at: time)
                return from
                    + distance.scaled(by: t * t * (3 - 2 * t))
                    + startVelocity.scaled(by: t * (1 - t) * (1 - t) * duration)
                    - endVelocity.scaled(by: t * t * (1 - t) * duration)
            case let .spring(spring):
                return from + spring.value(target: distance, initialVelocity: startVelocity, time: time)
            }
        }

        func velocity(at time: Double) -> Data {
            let distance = to - from
            switch interpolation {
            case let .linear(curve):
                guard duration > 0 else { return .zero }
                return distance.scaled(by: curve.velocity(at: progress(at: time)) / duration)
            case let .cubic(endVelocity):
                guard duration > 0 else { return endVelocity }
                let t = progress(at: time)
                return distance.scaled(by: 6 * t * (1 - t) / duration)
                    + startVelocity.scaled(by: (1 - t) * (1 - 3 * t))
                    + endVelocity.scaled(by: t * (3 * t - 2))
            case let .spring(spring):
                return spring.velocity(target: distance, initialVelocity: startVelocity, time: time)
            }
        }
    }
}
