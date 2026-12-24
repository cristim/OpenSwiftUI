// Copyright (C) 2026 Lubos Dolezel

import OpenAttributeGraphShims

@available(OpenSwiftUI_v1_0, *)
extension Gesture {
    /// Combines this gesture with one that can start only after this one has ended.
    @inlinable
    public func sequenced<Other>(before other: Other) -> SequenceGesture<Self, Other> where Other: Gesture {
        SequenceGesture(self, other)
    }
}

/// Two gestures, where the second gets events only after the first has ended.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct SequenceGesture<First, Second>: PrimitiveGesture, Gesture where First: Gesture, Second: Gesture {
    @frozen
    public enum Value {
        /// The first gesture has not ended.
        case first(First.Value)

        /// The first gesture has ended. The second value is nil until the second gesture has one.
        case second(First.Value, Second.Value?)
    }

    public var first: First

    public var second: Second

    @inlinable
    public init(_ first: First, _ second: Second) {
        (self.first, self.second) = (first, second)
    }

    nonisolated public static func _makeGesture(
        gesture: _GraphValue<Self>,
        inputs: _GestureInputs
    ) -> _GestureOutputs<Value> {
        let outputs1 = First.makeDebuggableGesture(
            gesture: gesture[offset: { .of(&$0.first) }],
            inputs: inputs
        )
        var secondInputs = inputs
        secondInputs.events = Attribute(SequenceEvents(
            events: inputs.events, phase: outputs1.phase, resetSeed: inputs.resetSeed, seen: [], lastResetSeed: 0
        ))
        secondInputs.resetSeed = Attribute(SequenceResetSeed(resetSeed: inputs.resetSeed, phase: outputs1.phase))
        // The second gesture can take over a press that began during the first.
        secondInputs.options.insert(.allowsIncompleteEventSequences)
        let outputs2 = Second.makeDebuggableGesture(
            gesture: gesture[offset: { .of(&$0.second) }],
            inputs: secondInputs
        )
        var outputs = _GestureOutputs(phase: Attribute(SequencePhase<First, Second>(
            phase1: outputs1.phase,
            phase2: outputs2.phase
        )))
        outputs.wrapDebugOutputs(
            Self.self,
            kind: .combiner,
            inputs: inputs,
            combiningOutputs: (outputs1, outputs2)
        )
        for key in inputs.preferences.keys {
            func project<K>(_ key: K.Type) where K: PreferenceKey {
                outputs[anyKey: key] = Attribute(SequencePreference<First.Value, K>(
                    value1: .init(base: AnyOptionalAttribute(outputs1[anyKey: key])),
                    value2: .init(base: AnyOptionalAttribute(outputs2[anyKey: key])),
                    phase1: outputs1.phase
                )).identifier
            }
            project(key)
        }
        return outputs
    }
}

@available(OpenSwiftUI_v1_0, *)
extension SequenceGesture.Value: Sendable where First.Value: Sendable, Second.Value: Sendable {}

@available(*, unavailable)
extension SequenceGesture: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension SequenceGesture: PrimitiveDebuggableGesture {}

@available(OpenSwiftUI_v1_0, *)
extension SequenceGesture.Value: Equatable where First.Value: Equatable, Second.Value: Equatable {}

/// The events for the second gesture: none before the first has ended, and then not the release that ended it.
private struct SequenceEvents<V>: StatefulRule {
    @Attribute var events: [EventID: any EventType]
    @Attribute var phase: GesturePhase<V>
    @Attribute var resetSeed: UInt32
    var seen: Set<EventID>
    var lastResetSeed: UInt32

    typealias Value = [EventID: any EventType]

    mutating func updateValue() {
        if lastResetSeed != resetSeed || !phase.isEnded {
            lastResetSeed = resetSeed
            seen = []
        }
        guard phase.isEnded else {
            value = [:]
            return
        }
        let passed = events.filter { id, event in
            seen.contains(id) || event.phase == .began || event.phase == .active
        }
        seen.formUnion(passed.keys)
        value = passed
    }
}

/// Starts the second gesture afresh when the first ends. Without it, a second gesture that failed during the first
/// would stay failed.
private struct SequenceResetSeed<V>: Rule {
    @Attribute var resetSeed: UInt32
    @Attribute var phase: GesturePhase<V>

    // Doubled, so that the seed of an ended first gesture differs from the next one of the sequence.
    var value: UInt32 { resetSeed &* 2 &+ (phase.isEnded ? 1 : 0) }
}

private struct SequencePhase<First, Second>: Rule where First: Gesture, Second: Gesture {
    @Attribute var phase1: GesturePhase<First.Value>
    @Attribute var phase2: GesturePhase<Second.Value>

    typealias Value = GesturePhase<SequenceGesture<First, Second>.Value>

    var value: Value {
        switch phase1 {
        case let .possible(first): .possible(first.map { .first($0) })
        case let .active(first): .active(.first(first))
        case .failed: .failed
        case let .ended(first):
            switch phase2 {
            // Active while it waits, so that `updating` learns that the first gesture has ended.
            case let .possible(second): .active(.second(first, second))
            case let .active(second): .active(.second(first, second))
            case let .ended(second): .ended(.second(first, second))
            case .failed: .failed
            }
        }
    }
}

private struct SequencePreference<V, Key>: Rule where Key: PreferenceKey {
    @OptionalAttribute var value1: Key.Value?
    @OptionalAttribute var value2: Key.Value?
    @Attribute var phase1: GesturePhase<V>

    typealias Value = Key.Value

    var value: Value {
        (phase1.isEnded ? value2 : value1) ?? Key.defaultValue
    }
}
