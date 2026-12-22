//
//  MagnificationGestureTests.swift
//  OpenSwiftUITests

#if os(macOS)
import Foundation
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct MagnificationGestureTests {
    @Test
    func changesAccumulateFromOne() {
        withFixture(MagnificationGesture()) { fixture in
            fixture.send(.began, initialScale: 1, scaleDelta: 0.25)
            #expect(fixture.phase == .active(1.25))
            fixture.send(.active, initialScale: 1.25, scaleDelta: 0.5)
            #expect(fixture.phase == .active(1.75))
            fixture.send(.ended, initialScale: 1.75, scaleDelta: 0)
            #expect(fixture.phase == .ended(1.75))
        }
    }

    @Test
    func nothingFiresBelowTheThreshold() {
        withFixture(MagnificationGesture(minimumScaleDelta: 0.5)) { fixture in
            fixture.send(.began, initialScale: 1, scaleDelta: 0.25)
            #expect(fixture.phase == .possible(nil))
            fixture.send(.ended, initialScale: 1.25, scaleDelta: 0)
            #expect(fixture.phase == .failed)
        }
    }

    @Test
    func staysRecognizedWhenTheScaleReturns() {
        withFixture(MagnificationGesture(minimumScaleDelta: 0.5)) { fixture in
            fixture.send(.began, initialScale: 1, scaleDelta: -0.5)
            #expect(fixture.phase == .active(0.5))
            fixture.send(.active, initialScale: 0.5, scaleDelta: 0.5)
            #expect(fixture.phase == .active(1))
        }
    }

    @Test
    func rotateEventsDuringAPinchAreIgnored() {
        withFixture(MagnificationGesture()) { fixture in
            fixture.send(.began, initialScale: 1, scaleDelta: 0)
            #expect(fixture.phase == .possible(nil))
            fixture.sendRotation(.began)
            #expect(fixture.phase == .possible(nil))
            fixture.send(.active, initialScale: 1, scaleDelta: 0.25)
            #expect(fixture.phase == .active(1.25))
        }
    }

    @Test
    func cancellingARecognizedPinchFails() {
        withFixture(MagnificationGesture()) { fixture in
            fixture.send(.began, initialScale: 1, scaleDelta: 0.25)
            #expect(fixture.phase == .active(1.25))
            fixture.send(.failed, initialScale: 1.25, scaleDelta: 0)
            #expect(fixture.phase == .failed)
        }
    }

    private func withFixture(_ gesture: MagnificationGesture, _ body: (Fixture) -> Void) {
        let graph = ViewGraph(rootViewType: EmptyView.self)
        graph.rootSubgraph.apply {
            body(Fixture(graph: graph, gesture: gesture))
        }
    }
}

@MainActor
private final class Fixture {
    let events = Attribute(value: [EventID: any EventType]())
    let binding = EventBinding(responder: ViewResponder())
    let outputs: _GestureOutputs<CGFloat>

    var phase: GesturePhase<CGFloat> { outputs.phase.value }

    init(graph: ViewGraph, gesture: MagnificationGesture) {
        var viewInputs = _ViewInputs(withoutGeometry: graph.graphInputs)
        viewInputs.position = Attribute(value: CGPoint.zero)
        viewInputs.transform = Attribute(value: ViewTransform())
        var inputs = _GestureInputs(
            viewInputs,
            viewSubgraph: graph.rootSubgraph,
            events: events,
            time: Attribute(value: Time.zero),
            resetSeed: Attribute(value: UInt32.zero),
            inheritedPhase: Attribute(value: .failed),
            gesturePreferenceKeys: Attribute(value: PreferenceKeys())
        )
        inputs.options.setValue(true, for: .preconvertedEventLocations)
        outputs = MagnificationGesture._makeGesture(
            gesture: _GraphValue(Attribute(value: gesture)),
            inputs: inputs
        )
    }

    func sendRotation(_ phase: EventPhase) {
        events.value = [
            EventID(type: RotateEvent.self, serial: 0): RotateEvent(
                timestamp: .zero,
                phase: phase,
                binding: binding,
                globalLocation: .zero,
                angleDelta: .zero,
                initialAngle: .zero
            )
        ]
    }

    func send(_ phase: EventPhase, initialScale: CGFloat, scaleDelta: CGFloat) {
        events.value = [
            EventID(type: MagnifyEvent.self, serial: 0): MagnifyEvent(
                timestamp: .zero,
                phase: phase,
                binding: binding,
                globalLocation: .zero,
                scaleDelta: scaleDelta,
                initialScale: initialScale
            )
        ]
    }
}
#endif
