//
//  ModifiersGestureTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct ModifiersGestureTests {
    @Test(arguments: [
        (EventModifiers([]), false),
        (EventModifiers.shift, false),
        (EventModifiers.command, true),
        (EventModifiers([.command, .capsLock]), true),
    ])
    func requiredModifiersMustBeHeld(held: EventModifiers, recognized: Bool) {
        withFixture { fixture in
            fixture.send(.began, modifiers: held)
            #expect(fixture.phase.isActive == recognized)
            #expect(fixture.phase.isFailed == !recognized)
        }
    }

    @Test
    func releasingTheKeyBeforeTheEndFails() {
        withFixture { fixture in
            fixture.send(.began, modifiers: .command)
            #expect(fixture.phase.isActive)
            fixture.send(.ended, modifiers: [])
            #expect(fixture.phase.isFailed)
        }
    }

    @Test(arguments: [
        (NSEvent.ModifierFlags([]), [1, 0, 0]),
        (NSEvent.ModifierFlags.command, [0, 1, 0]),
        (NSEvent.ModifierFlags.shift, [0, 0, 1]),
    ])
    func clickReachesOnlyTheMatchingAction(flags: NSEvent.ModifierFlags, expected: [Int]) throws {
        try Semantics.v6.test {
            var counts = [0, 0, 0]
            let view = Color.red
                .gesture(TapGesture().modifiers(.command).onEnded { counts[1] += 1 })
                .gesture(TapGesture().modifiers(.shift).onEnded { counts[2] += 1 })
                .onTapGesture { counts[0] += 1 }
            _ = NSApplication.shared
            let frame = CGRect(x: 0, y: 0, width: 100, height: 80)
            let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            defer { window.close() }
            let host = NSHostingView(rootView: view)
            host.sizingOptions = []
            host.frame = frame
            window.contentView = host
            host.updateViewGraph { $0.instantiateIfNeeded() }
            let recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
            let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated().map { index, type in
                try #require(NSEvent.mouseEvent(
                    with: type,
                    location: CGPoint(x: 50, y: 40),
                    modifierFlags: flags,
                    timestamp: 1 + Double(index) / 10,
                    windowNumber: window.windowNumber,
                    context: nil,
                    eventNumber: index + 1,
                    clickCount: 1,
                    pressure: type == .leftMouseDown ? 1 : 0
                ))
            }
            Update.perform {
                recognizer.mouseDown(with: events[0])
                recognizer.mouseUp(with: events[1])
            }
            #expect(counts == expected)
        }
    }

    private func withFixture(_ body: (Fixture) -> Void) {
        let graph = ViewGraph(rootViewType: EmptyView.self)
        graph.rootSubgraph.apply {
            body(Fixture(graph: graph))
        }
    }
}

@MainActor
private final class Fixture {
    let events = Attribute(value: [EventID: any EventType]())
    let binding = EventBinding(responder: ViewResponder())
    let outputs: _GestureOutputs<MouseEvent>

    var phase: GesturePhase<MouseEvent> { outputs.phase.value }

    init(graph: ViewGraph) {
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
        let gesture = EventListener<MouseEvent>().modifiers(.command)
        outputs = _ModifiersGesture<EventListener<MouseEvent>>._makeGesture(
            gesture: _GraphValue(Attribute(value: gesture)),
            inputs: inputs
        )
    }

    func send(_ phase: EventPhase, modifiers: EventModifiers) {
        events.value = [
            EventID(type: MouseEvent.self, serial: 0): MouseEvent(
                timestamp: .zero,
                binding: binding,
                button: .primary,
                phase: phase,
                location: .zero,
                globalLocation: .zero,
                modifiers: modifiers
            )
        ]
    }
}
#endif
