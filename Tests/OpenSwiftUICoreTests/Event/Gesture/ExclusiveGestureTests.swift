// Copyright (C) 2026 Darling contributors

import Foundation
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly) @testable import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct ExclusiveGestureTests {
    /// A gesture with a phase that the test sets.
    private struct Manual: PrimitiveGesture, Gesture {
        let phase: Attribute<GesturePhase<Int>>

        nonisolated static func _makeGesture(
            gesture: _GraphValue<Self>,
            inputs: _GestureInputs
        ) -> _GestureOutputs<Int> {
            _GestureOutputs(phase: gesture.value.value.phase)
        }
    }

    @Test(arguments: [
        (GesturePhase<Int>.failed, GesturePhase<Int>.possible(nil), GesturePhase<ExclusiveGesture<Manual, Manual>.Value>.possible(nil)),
        (.failed, .possible(2), .possible(.second(2))),
        (.failed, .active(2), .active(.second(2))),
        (.failed, .ended(2), .ended(.second(2))),
        (.failed, .failed, .failed),
        (.possible(nil), .possible(nil), .possible(nil)),
        (.possible(nil), .failed, .possible(nil)),
        (.possible(1), .active(2), .active(.second(2))),
        (.active(1), .active(2), .active(.first(1))),
        (.ended(1), .ended(2), .ended(.first(1))),
    ])
    private func phase(
        first: GesturePhase<Int>,
        second: GesturePhase<Int>,
        expected: GesturePhase<ExclusiveGesture<Manual, Manual>.Value>
    ) {
        let graph = ViewGraph(rootViewType: EmptyView.self)
        graph.rootSubgraph.apply {
            var viewInputs = _ViewInputs(withoutGeometry: graph.graphInputs)
            viewInputs.position = Attribute(value: .zero)
            viewInputs.transform = Attribute(value: ViewTransform())
            let inputs = _GestureInputs(
                viewInputs,
                viewSubgraph: graph.rootSubgraph,
                events: Attribute(value: [:]),
                time: Attribute(value: .zero),
                resetSeed: Attribute(value: 0),
                inheritedPhase: Attribute(value: .failed),
                gesturePreferenceKeys: Attribute(value: PreferenceKeys())
            )
            let gesture = ExclusiveGesture(
                Manual(phase: Attribute(value: first)),
                Manual(phase: Attribute(value: second))
            )
            let outputs = ExclusiveGesture._makeGesture(gesture: _GraphValue(Attribute(value: gesture)), inputs: inputs)
            #expect(outputs.phase.value == expected)
        }
    }
}
