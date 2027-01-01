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
    func releasingTheKeyAfterThePressDoesNotFail() {
        withFixture { fixture in
            fixture.send(.began, modifiers: .command)
            #expect(fixture.phase.isActive)
            fixture.send(.ended, modifiers: [])
            #expect(fixture.phase.isTerminal && !fixture.phase.isFailed)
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

    @Test
    func theNextPressIsJudgedAnew() {
        withFixture { fixture in
            fixture.send(.began, modifiers: .command)
            #expect(fixture.phase.isActive)
            fixture.events.value = [:]
            fixture.resetSeed.value = 1
            #expect(!fixture.phase.isFailed)
            fixture.send(.began, modifiers: [])
            #expect(fixture.phase.isFailed)
        }
    }

    // The drag takes over a running press, and is judged by the first event it gets.
    @Test(arguments: [
        // The flags of the long press, of the drag and of the release.
        ([NSEvent.ModifierFlags.command, .command, .command], 2),
        ([[], .command, .command], 2),
        ([.command, .command, []], 2),
        ([.command, [], []], 0),
        ([.command, [], .command], 0),
    ])
    func aModifiedDragAfterALongPressNeedsTheKeyAtTheHandover(flags: [NSEvent.ModifierFlags], count: Int) throws {
        try Semantics.v6.test {
            var ended = 0
            let gesture = LongPressGesture(minimumDuration: 0.1)
                .sequenced(before: DragGesture(minimumDistance: 0).modifiers(.command))
                .onEnded { _ in ended += 1 }
            let host = try Host(Color.red.gesture(gesture))
            defer { host.close() }
            for _ in 0 ..< 2 {
                try host.send(.leftMouseDown, flags[0])
                host.wait(0.3)
                try host.send(.leftMouseDragged, flags[1], x: 55)
                try host.send(.leftMouseUp, flags[2], x: 55)
                host.wait(0.1)
                host.reset()
            }
            #expect(ended == count)
        }
    }

    @Test(arguments: [
        // The flags of the first and of the second click.
        ([NSEvent.ModifierFlags.command, []], 1),
        ([[], .command], 0),
    ])
    func aModifiedDoubleTapNeedsTheKeyAtTheFirstClick(flags: [NSEvent.ModifierFlags], count: Int) throws {
        try Semantics.v6.test {
            var ended = 0
            let gesture = TapGesture(count: 2).modifiers(.command).onEnded { ended += 1 }
            let host = try Host(Color.red.gesture(gesture))
            defer { host.close() }
            for (index, flags) in flags.enumerated() {
                try host.send(.leftMouseDown, flags, clickCount: index + 1)
                try host.send(.leftMouseUp, flags, clickCount: index + 1)
            }
            host.wait(0.1)
            #expect(ended == count)
        }
    }

    // Updates without events, such as the timer's, must not bring a failed gesture back.
    @Test
    func theFailureLastsUntilTheGestureIsReset() {
        withFixture { fixture in
            fixture.send(.began, modifiers: [])
            #expect(fixture.phase.isFailed)
            fixture.events.value = [:]
            #expect(fixture.phase.isFailed)
            fixture.send(.ended, modifiers: .command)
            #expect(fixture.phase.isFailed)
            fixture.events.value = [:]
            fixture.resetSeed.value = 1
            #expect(!fixture.phase.isFailed)
            fixture.send(.began, modifiers: .command)
            #expect(fixture.phase.isActive)
        }
    }

    enum Order: CaseIterable {
        case modifiersThenEnded, endedThenModifiers
    }

    enum Click: CaseIterable {
        case plain, command, shift, double
    }

    // The plain tap waits behind the double tap, and so for the modified taps to stay failed. With `onEnded` inside
    // `modifiers`, macOS also runs the closures of refused taps for the plain and the Shift click; this library does not.
    @Test(arguments: Order.allCases, Click.allCases)
    func aClickBehindADoubleTapReachesItsAction(order: Order, click: Click) throws {
        try Semantics.v6.test {
            var log: [Click] = []
            func tap(_ modifiers: EventModifiers, _ result: Click) -> AnyGesture<Void> {
                switch order {
                case .modifiersThenEnded:
                    AnyGesture(TapGesture().modifiers(modifiers).onEnded { log.append(result) })
                case .endedThenModifiers:
                    AnyGesture(TapGesture().onEnded { log.append(result) }.modifiers(modifiers))
                }
            }
            let gesture = TapGesture(count: 2).onEnded { log.append(.double) }
                .exclusively(before: tap(.command, .command))
                .exclusively(before: tap(.shift, .shift))
                .exclusively(before: TapGesture().onEnded { log.append(.plain) })
            let host = try Host(Color.red.gesture(gesture))
            defer { host.close() }
            let flags: NSEvent.ModifierFlags = click == .command ? .command : click == .shift ? .shift : []
            for _ in 0 ..< 2 {
                try host.send(.leftMouseDown, flags)
                try host.send(.leftMouseUp, flags)
                if click == .double {
                    try host.send(.leftMouseDown, flags, clickCount: 2)
                    try host.send(.leftMouseUp, flags, clickCount: 2)
                }
                // Past the double tap's deadline.
                host.wait(0.8)
                host.reset()
            }
            #expect(log == [click, click])
        }
    }

    @Test(arguments: Order.allCases, [
        // The flags of the press, the drag and the release.
        ([NSEvent.ModifierFlags.command, .command, .command], Click.command),
        ([[], [], []], .plain),
        // Released after the press, or pressed again: the drag goes on.
        ([.command, [], []], .command),
        ([.command, [], .command], .command),
        // Pressed only after the press: the modified drag stays failed.
        ([[], .command, .command], .plain),
    ])
    func aModifiedDragNeedsTheKeyAtThePress(order: Order, drag: ([NSEvent.ModifierFlags], Click)) throws {
        let (flags, result) = drag
        try Semantics.v6.test {
            var log: [Click] = []
            let base = DragGesture(minimumDistance: 0)
            let modified = switch order {
            case .modifiersThenEnded: AnyGesture(base.modifiers(.command).onEnded { _ in log.append(.command) })
            case .endedThenModifiers: AnyGesture(base.onEnded { _ in log.append(.command) }.modifiers(.command))
            }
            // The plain drag behind it keeps the press alive when the modified one fails.
            let gesture = modified.exclusively(before: base.onEnded { _ in log.append(.plain) })
            let host = try Host(Color.red.gesture(gesture))
            defer { host.close() }
            // Twice, for the reset in between.
            for _ in 0 ..< 2 {
                try host.send(.leftMouseDown, flags[0])
                try host.send(.leftMouseDragged, flags[1], x: 60)
                try host.send(.leftMouseUp, flags[2], x: 70)
                host.wait(0.1)
                host.reset()
            }
            #expect(log == [result, result])
        }
    }

    @Test(arguments: Order.allCases, [
        // The flags of the press and of the release.
        ([NSEvent.ModifierFlags.command, []], 2),
        ([[], .command], 0),
    ])
    func aModifiedTapNeedsTheKeyAtThePress(order: Order, tap: ([NSEvent.ModifierFlags], Int)) throws {
        let (flags, count) = tap
        try Semantics.v6.test {
            var ended = 0
            let gesture = switch order {
            case .modifiersThenEnded: AnyGesture(TapGesture().modifiers(.command).onEnded { ended += 1 })
            case .endedThenModifiers: AnyGesture(TapGesture().onEnded { ended += 1 }.modifiers(.command))
            }
            let host = try Host(Color.red.gesture(gesture))
            defer { host.close() }
            for _ in 0 ..< 2 {
                try host.send(.leftMouseDown, flags[0])
                try host.send(.leftMouseUp, flags[1])
                host.wait(0.1)
                host.reset()
            }
            #expect(ended == count)
        }
    }

    @Test(arguments: [false, true])
    func aSecondButtonEndsTheModifiedGestureUntilTheNextClick(drags: Bool) throws {
        try Semantics.v6.test {
            var ended = 0
            let gesture = drags
                ? AnyGesture(DragGesture(minimumDistance: 0).modifiers(.command).onEnded { _ in ended += 1 }.map { _ in })
                : AnyGesture(TapGesture().modifiers(.command).onEnded { ended += 1 })
            let host = try Host(Color.red.gesture(gesture))
            defer { host.close() }
            try host.send(.leftMouseDown, .command)
            try host.send(.rightMouseDown, .command)
            try host.send(.rightMouseUp, .command)
            try host.send(.leftMouseUp, .command)
            host.wait(0.1)
            #expect(ended == 0)
            host.reset()
            try host.send(.leftMouseDown, .command)
            try host.send(.leftMouseUp, .command)
            host.wait(0.1)
            #expect(ended == 1)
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
private struct Host<Content: View> {
    let window: NSWindow
    let recognizer: AppKitGestureRecognizer

    init(_ view: Content) throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 100, height: 80)
        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        host.updateViewGraph { $0.instantiateIfNeeded() }
        recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
    }

    func send(_ type: NSEvent.EventType, _ flags: NSEvent.ModifierFlags, clickCount: Int = 1, x: CGFloat = 50) throws {
        // The graph's timers run on the system's uptime.
        let event = try #require(NSEvent.mouseEvent(
            with: type, location: CGPoint(x: x, y: 40), modifierFlags: flags,
            timestamp: Time.systemUptime.seconds, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: clickCount, pressure: type == .leftMouseUp ? 0 : 1
        ))
        Update.perform {
            switch type {
            case .leftMouseDown: recognizer.mouseDown(with: event)
            case .leftMouseDragged: recognizer.mouseDragged(with: event)
            case .rightMouseDown: recognizer.rightMouseDown(with: event)
            case .rightMouseUp: recognizer.rightMouseUp(with: event)
            default: recognizer.mouseUp(with: event)
            }
        }
    }

    func reset() {
        Update.perform { recognizer.reset() }
    }

    func wait(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
    }

    func close() {
        window.close()
    }
}

@MainActor
private final class Fixture {
    let events = Attribute(value: [EventID: any EventType]())
    let resetSeed = Attribute(value: UInt32.zero)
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
            resetSeed: resetSeed,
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
