// Copyright (C) 2026 Darling contributors

// MARK: - KeyframeTrackContent

/// One or more consecutive keyframes of a track.
@available(OpenSwiftUI_v5_0, *)
public protocol KeyframeTrackContent<Value> {
    associatedtype Value: Animatable = Body.Value

    associatedtype Body: KeyframeTrackContent

    /// The keyframes that this type stands for.
    @KeyframeTrackContentBuilder<Value>
    var body: Body { get }

    func _resolve(into content: inout _ResolvedKeyframeTrackContent<Value>)
}

@available(OpenSwiftUI_v5_0, *)
extension KeyframeTrackContent where Value == Body.Value {
    public func _resolve(into content: inout _ResolvedKeyframeTrackContent<Value>) {
        body._resolve(into: &content)
    }
}

// MARK: - _ResolvedKeyframeTrackContent

/// The keyframes of a ``KeyframeTrackContent`` value, in the order in which
/// they are declared.
@available(OpenSwiftUI_v5_0, *)
public struct _ResolvedKeyframeTrackContent<Value> where Value: Animatable {
    var keyframes: [ResolvedKeyframe<Value.AnimatableData>] = []
}

// MARK: - KeyframeTrackContentBuilder

/// Builds the content of a ``KeyframeTrack`` from a closure.
@available(OpenSwiftUI_v5_0, *)
@resultBuilder
public struct KeyframeTrackContentBuilder<Value> where Value: Animatable {
    public static func buildExpression<K>(
        _ expression: K
    ) -> K where Value == K.Value, K: KeyframeTrackContent {
        expression
    }

    public static func buildArray(
        _ components: [some KeyframeTrackContent<Value>]
    ) -> some KeyframeTrackContent<Value> {
        ArrayKeyframeTrackContent(components: components)
    }

    public static func buildEither<First, Second>(
        first component: First
    ) -> Conditional<Value, First, Second>
        where Value == First.Value, First: KeyframeTrackContent, Second: KeyframeTrackContent, First.Value == Second.Value
    {
        .init(storage: .first(component))
    }

    public static func buildEither<First, Second>(
        second component: Second
    ) -> Conditional<Value, First, Second>
        where Value == First.Value, First: KeyframeTrackContent, Second: KeyframeTrackContent, First.Value == Second.Value
    {
        .init(storage: .second(component))
    }

    public static func buildPartialBlock<K>(
        first: K
    ) -> K where Value == K.Value, K: KeyframeTrackContent {
        first
    }

    public static func buildPartialBlock(
        accumulated: some KeyframeTrackContent<Value>,
        next: some KeyframeTrackContent<Value>
    ) -> some KeyframeTrackContent<Value> {
        MergedKeyframeTrackContent(first: accumulated, second: next)
    }

    public static func buildBlock() -> some KeyframeTrackContent<Value> {
        EmptyKeyframeTrackContent<Value>()
    }

    /// The content of an `if` or `switch` statement.
    public struct Conditional<ConditionalValue, First, Second>: KeyframeTrackContent
        where ConditionalValue == First.Value, First: KeyframeTrackContent, Second: KeyframeTrackContent, First.Value == Second.Value
    {
        public typealias Value = ConditionalValue

        enum Storage {
            case first(First)
            case second(Second)
        }

        var storage: Storage

        public var body: Conditional { self }

        public func _resolve(into content: inout _ResolvedKeyframeTrackContent<ConditionalValue>) {
            switch storage {
            case let .first(first): first._resolve(into: &content)
            case let .second(second): second._resolve(into: &content)
            }
        }
    }
}

struct EmptyKeyframeTrackContent<Value>: KeyframeTrackContent where Value: Animatable {
    var body: EmptyKeyframeTrackContent { self }

    func _resolve(into _: inout _ResolvedKeyframeTrackContent<Value>) {}
}

struct MergedKeyframeTrackContent<First, Second>: KeyframeTrackContent
    where First: KeyframeTrackContent, Second: KeyframeTrackContent, First.Value == Second.Value
{
    var first: First
    var second: Second

    var body: MergedKeyframeTrackContent { self }

    func _resolve(into content: inout _ResolvedKeyframeTrackContent<First.Value>) {
        first._resolve(into: &content)
        second._resolve(into: &content)
    }
}

struct ArrayKeyframeTrackContent<Element>: KeyframeTrackContent where Element: KeyframeTrackContent {
    var components: [Element]

    var body: ArrayKeyframeTrackContent { self }

    func _resolve(into content: inout _ResolvedKeyframeTrackContent<Element.Value>) {
        for component in components {
            component._resolve(into: &content)
        }
    }
}
