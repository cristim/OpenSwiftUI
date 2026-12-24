// Copyright (C) 2026 Lubos Dolezel

import Foundation
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly) @testable import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct LongPressAndSequenceGestureTests {
    @Test
    func longPressEndsWhenTheTimeIsUp() {
        withFixture(LongPressGesture(minimumDuration: 0.5)) { fixture in
            #expect(fixture.phase == .possible(nil))
            fixture.send(.began, time: 10)
            #expect(fixture.phase == .active(true))
            fixture.time.value = Time(seconds: 10.4)
            #expect(fixture.phase == .active(true))
            fixture.time.value = Time(seconds: 10.5)
            #expect(fixture.phase == .ended(true))
        }
    }

    @Test
    func longPressWaitsForInnerGesturesToFail() {
        withFixture(LongPressGesture(minimumDuration: 0.5)) { fixture in
            fixture.inheritedPhase.value = []
            fixture.send(.began, time: 10)
            #expect(fixture.phase == .possible(true))
            fixture.time.value = Time(seconds: 10.6)
            #expect(fixture.phase == .possible(true))
            fixture.inheritedPhase.value = .failed
            #expect(fixture.phase == .ended(true))
        }
    }

    @Test
    func longPressDefaults() {
        let gesture = LongPressGesture()
        #expect(gesture.minimumDuration == 0.5 && gesture.maximumDistance == 10)
    }

    @Test
    func longPressFailsOnAnEarlyRelease() {
        withFixture(LongPressGesture(minimumDuration: 0.5)) { fixture in
            fixture.send(.began, time: 10)
            #expect(fixture.phase == .active(true))
            fixture.send(.ended, time: 10.2)
            #expect(fixture.phase == .failed)
        }
    }

    @Test(arguments: [(CGFloat(9), true), (11, false)])
    func longPressFailsAfterMovingTooFar(distance: CGFloat, continues: Bool) {
        withFixture(LongPressGesture(minimumDuration: 0.5, maximumDistance: 10)) { fixture in
            fixture.send(.began, time: 10)
            #expect(fixture.phase == .active(true))
            fixture.send(.active, x: distance, time: 10.2)
            #expect(fixture.phase == (continues ? .active(true) : .failed))
        }
    }

    @Test
    func longPressIgnoresTheSecondaryButton() {
        withFixture(LongPressGesture(minimumDuration: 0)) { fixture in
            fixture.send(.began, button: .secondary, time: 10)
            #expect(!fixture.phase.isActive && !fixture.phase.isEnded)
        }
    }

    @Test
    func theSecondGestureTakesOverThePress() {
        let gesture = LongPressGesture(minimumDuration: 0.5).sequenced(before: Travel())
        withFixture(gesture) { fixture in
            #expect(fixture.phase == .possible(nil))
            fixture.send(.began, x: 5, time: 10)
            #expect(fixture.phase == .active(.first(true)))
            fixture.events.value = [:]
            fixture.time.value = Time(seconds: 10.5)
            #expect(fixture.phase == .active(.second(true, nil)))
            fixture.send(.active, x: 6, time: 10.6)
            #expect(fixture.phase == .active(.second(true, 0)))
            fixture.send(.active, x: 46, time: 10.7)
            #expect(fixture.phase == .active(.second(true, 40)))
            fixture.send(.ended, x: 56, time: 10.8)
            #expect(fixture.phase == .ended(.second(true, 50)))
        }
    }

    @Test
    func theReleaseOfTheFirstGestureDoesNotReachTheSecond() {
        withFixture(Press().sequenced(before: Travel())) { fixture in
            fixture.send(.began, time: 10)
            #expect(fixture.phase == .active(.first(true)))
            fixture.send(.ended, time: 10.1)
            #expect(fixture.phase == .active(.second(true, nil)))
            fixture.send(.began, id: 1, time: 10.2)
            #expect(fixture.phase == .active(.second(true, 0)))
            fixture.send(.ended, id: 1, x: 3, time: 10.3)
            #expect(fixture.phase == .ended(.second(true, 3)))
        }
    }

    @Test
    func aSequenceCanRunAgainAfterAReset() {
        withFixture(Press().sequenced(before: Press())) { fixture in
            for round in 0 ..< 3 {
                fixture.resetSeed.value = UInt32(round)
                let id = round * 2
                fixture.send(.began, id: id, time: 10)
                #expect(fixture.phase == .active(.first(true)))
                fixture.send(.ended, id: id, time: 10.1)
                #expect(fixture.phase == .active(.second(true, nil)))
                fixture.send(.began, id: id + 1, time: 10.2)
                #expect(fixture.phase == .active(.second(true, true)))
                fixture.send(.ended, id: id + 1, time: 10.3)
                #expect(fixture.phase == .ended(.second(true, true)))
            }
        }
    }

    @Test
    func aFailedFirstGestureFailsTheSequence() {
        withFixture(LongPressGesture().sequenced(before: Travel())) { fixture in
            fixture.send(.began, time: 10)
            #expect(fixture.phase == .active(.first(true)))
            fixture.send(.ended, time: 10.1)
            #expect(fixture.phase == .failed)
        }
    }

    @Test
    func aSecondGestureThatFailedDuringTheFirstStartsAfresh() {
        let second = PhaseBox<Bool>()
        let tap = Press().dependency(.failIfActive).map { $0 }
        withFixture(Press().sequenced(before: Observed(base: tap, box: second))) { fixture in
            fixture.inheritedPhase.value = .active
            fixture.send(.began, id: 0, time: 10)
            #expect(fixture.phase == .active(.first(true)))
            #expect(second.phase?.value == .failed)
            fixture.inheritedPhase.value = .failed
            fixture.send(.ended, id: 0, time: 10.1)
            #expect(fixture.phase == .active(.second(true, nil)))
            fixture.send(.began, id: 1, time: 10.2)
            #expect(fixture.phase == .active(.second(true, true)))
            fixture.send(.ended, id: 1, time: 10.3)
            #expect(fixture.phase == .ended(.second(true, true)))
        }
    }

    private func withFixture<G: Gesture>(_ gesture: G, _ body: (Fixture<G>) -> Void) {
        let graph = ViewGraph(rootViewType: EmptyView.self)
        graph.rootSubgraph.apply { body(Fixture(gesture, graph: graph)) }
    }
}

/// Active while the button is down.
private struct Press: Gesture {
    var body: some Gesture<Bool> {
        EventListener<MouseEvent>().map { _ in true }
    }
}

private final class PhaseBox<V> {
    var phase: Attribute<GesturePhase<V>>?
}

/// Lets a test read the phase of a gesture inside another one.
private struct Observed<Base: Gesture>: PrimitiveGesture, Gesture {
    var base: Base
    let box: PhaseBox<Base.Value>

    nonisolated static func _makeGesture(
        gesture: _GraphValue<Self>,
        inputs: _GestureInputs
    ) -> _GestureOutputs<Base.Value> {
        let outputs = Base.makeDebuggableGesture(gesture: gesture[offset: { .of(&$0.base) }], inputs: inputs)
        gesture.value.value.box.phase = outputs.phase
        return outputs
    }
}

/// The horizontal distance from the first event it gets.
private struct Travel: Gesture {
    struct StateType: GestureStateProtocol {
        var start: CGFloat?
    }

    var body: some Gesture<CGFloat> {
        StateType.gesture(
            content: EventListener<MouseEvent>()
        ) { (state: inout StateType, phase: GesturePhase<MouseEvent>) -> GesturePhase<CGFloat> in
            guard let x = phase.unwrapped?.globalLocation.x else { return phase.withValue(0) }
            let start = state.start ?? x
            state.start = start
            return phase.withValue(x - start)
        }
    }
}

private final class Fixture<G: Gesture> {
    let events = Attribute(value: [EventID: any EventType]())
    let resetSeed = Attribute(value: UInt32.zero)
    let inheritedPhase = Attribute(value: _GestureInputs.InheritedPhase.failed)
    let time = Attribute(value: Time.zero)
    let binding = EventBinding(responder: ViewResponder())
    let outputs: _GestureOutputs<G.Value>

    var phase: GesturePhase<G.Value> { outputs.phase.value }

    init(_ gesture: G, graph: ViewGraph) {
        var viewInputs = _ViewInputs(withoutGeometry: graph.graphInputs)
        viewInputs.position = Attribute(value: .zero)
        viewInputs.transform = Attribute(value: ViewTransform())
        let inputs = _GestureInputs(
            viewInputs,
            viewSubgraph: graph.rootSubgraph,
            events: events,
            time: time,
            resetSeed: resetSeed,
            inheritedPhase: inheritedPhase,
            gesturePreferenceKeys: Attribute(value: PreferenceKeys())
        )
        outputs = G._makeGesture(gesture: _GraphValue(Attribute(value: gesture)), inputs: inputs)
    }

    func send(
        _ phase: EventPhase,
        id: Int = 0,
        button: MouseEvent.Button = .primary,
        x: CGFloat = 0,
        time seconds: Double
    ) {
        let point = CGPoint(x: x, y: 0)
        time.value = Time(seconds: seconds)
        events.value = [
            EventID(type: MouseEvent.self, serial: id): MouseEvent(
                timestamp: Time(seconds: seconds), binding: binding, button: button, phase: phase,
                location: point, globalLocation: point, modifiers: []
            )
        ]
    }
}
