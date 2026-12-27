// Copyright (C) 2026 Darling contributors

// MARK: - Keyframes

/// The tracks that animate a value, each of them one property of it.
@available(OpenSwiftUI_v5_0, *)
public protocol Keyframes<Value> {
    /// The animated type.
    associatedtype Value = Body.Value

    /// The type of ``body``.
    associatedtype Body: Keyframes

    /// The tracks, or other keyframes, that this type stands for.
    @KeyframesBuilder<Value>
    var body: Body { get }

    func _resolve(
        into keyframes: inout _ResolvedKeyframes<Value>,
        initialValue: Value,
        initialVelocity: Value?
    )
}

@available(OpenSwiftUI_v5_0, *)
extension Keyframes where Value == Body.Value {
    public func _resolve(
        into keyframes: inout _ResolvedKeyframes<Value>,
        initialValue: Value,
        initialVelocity: Value?
    ) {
        body._resolve(into: &keyframes, initialValue: initialValue, initialVelocity: initialVelocity)
    }
}

@available(OpenSwiftUI_v5_0, *)
extension Never: Keyframes {
    public func _resolve(
        into keyframes: inout _ResolvedKeyframes<Never>,
        initialValue: Never,
        initialVelocity: Never?
    ) {}
}

// MARK: - PrimitiveKeyframes

/// Keyframes that resolve themselves instead of having a body.
package protocol PrimitiveKeyframes: Keyframes where Body == Never {}

@available(OpenSwiftUI_v5_0, *)
extension PrimitiveKeyframes {
    public var body: Never {
        preconditionFailure("body() should not be called on \(Self.self).")
    }
}

// MARK: - _ResolvedKeyframes

/// The tracks of a ``Keyframes`` value, in the order in which they are declared.
@available(OpenSwiftUI_v5_0, *)
public struct _ResolvedKeyframes<Value> {
    struct Track {
        var duration: Double
        var updateValue: (inout Value, Double) -> Void
        var updateVelocity: (inout Value, Double) -> Void
    }

    var tracks: [Track] = []
}

// MARK: - KeyframesBuilder

/// Builds ``Keyframes`` from a closure.
///
/// The closure lists either tracks, or the keyframes of a single track for
/// the entire value.
@available(OpenSwiftUI_v5_0, *)
@resultBuilder
public struct KeyframesBuilder<Value> {
    public static func buildExpression<Content>(
        _ expression: Content
    ) -> Content where Value == Content.Value, Content: KeyframeTrackContent {
        expression
    }

    public static func buildArray(
        _ components: [some KeyframeTrackContent<Value>]
    ) -> some KeyframeTrackContent<Value> {
        ArrayKeyframeTrackContent(components: components)
    }

    public static func buildEither<First, Second>(
        first component: First
    ) -> KeyframeTrackContentBuilder<Value>.Conditional<Value, First, Second>
        where Value == First.Value, First: KeyframeTrackContent, Second: KeyframeTrackContent, First.Value == Second.Value
    {
        .init(storage: .first(component))
    }

    public static func buildEither<First, Second>(
        second component: Second
    ) -> KeyframeTrackContentBuilder<Value>.Conditional<Value, First, Second>
        where Value == First.Value, First: KeyframeTrackContent, Second: KeyframeTrackContent, First.Value == Second.Value
    {
        .init(storage: .second(component))
    }

    public static func buildPartialBlock<Content>(
        first: Content
    ) -> Content where Value == Content.Value, Content: KeyframeTrackContent {
        first
    }

    public static func buildPartialBlock(
        accumulated: some KeyframeTrackContent<Value>,
        next: some KeyframeTrackContent<Value>
    ) -> some KeyframeTrackContent<Value> {
        MergedKeyframeTrackContent(first: accumulated, second: next)
    }

    public static func buildBlock() -> some KeyframeTrackContent<Value> where Value: Animatable {
        EmptyKeyframeTrackContent<Value>()
    }

    public static func buildFinalResult<Content>(
        _ component: Content
    ) -> KeyframeTrack<Value, Value, Content> where Value == Content.Value, Content: KeyframeTrackContent {
        KeyframeTrack { component }
    }

    public static func buildExpression<Content>(
        _ expression: Content
    ) -> Content where Value == Content.Value, Content: Keyframes {
        expression
    }

    public static func buildPartialBlock<Content>(
        first: Content
    ) -> Content where Value == Content.Value, Content: Keyframes {
        first
    }

    public static func buildPartialBlock(
        accumulated: some Keyframes<Value>,
        next: some Keyframes<Value>
    ) -> some Keyframes<Value> {
        MergedKeyframes(first: accumulated, second: next)
    }

    @_disfavoredOverload
    public static func buildBlock() -> some Keyframes<Value> {
        EmptyKeyframes<Value>()
    }

    public static func buildFinalResult<Content>(
        _ component: Content
    ) -> Content where Value == Content.Value, Content: Keyframes {
        component
    }
}

private struct EmptyKeyframes<Value>: PrimitiveKeyframes {
    func _resolve(into _: inout _ResolvedKeyframes<Value>, initialValue _: Value, initialVelocity _: Value?) {}
}

private struct MergedKeyframes<First, Second>: PrimitiveKeyframes
    where First: Keyframes, Second: Keyframes, First.Value == Second.Value
{
    var first: First
    var second: Second

    func _resolve(
        into keyframes: inout _ResolvedKeyframes<First.Value>,
        initialValue: First.Value,
        initialVelocity: First.Value?
    ) {
        first._resolve(into: &keyframes, initialValue: initialValue, initialVelocity: initialVelocity)
        second._resolve(into: &keyframes, initialValue: initialValue, initialVelocity: initialVelocity)
    }
}
