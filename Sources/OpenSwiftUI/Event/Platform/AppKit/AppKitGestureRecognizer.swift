//
//  AppKitGestureRecognizer.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: Complete
//  ID: 25FE44535476195900B7BAAA6C5B48FF (SwiftUI)

#if os(macOS)
import AppKit
import COpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore

// MARK: - AppKitGestureRecognizer

class AppKitGestureRecognizer: NSGestureRecognizer {
    private weak var eventBridge: EventBindingBridge?
    private var gestureCategory: GestureCategory = []
    private var lastInheritedPhase: _GestureInputs.InheritedPhase?
    private var lastState: State?
    private var mouseSeed: Int = 0
    private var platformViewOwnsMouse = false
    private var magnifySeed: Int = 0
    private var accumulatedMagnification: CGFloat = 1
    private var rotateSeed: Int = 0
    private var accumulatedRotation: Angle = .zero

    /// The last primary press, if SwiftUI content took it.
    private(set) var takenMouseDown: NSEvent?

    /// The last primary press, while a platform view owns it.
    private var heldMouseDown: NSEvent?

    /// Whether the release of the last press taken has not come yet.
    private var pressIsOpen = false

    init(eventBridge: EventBindingBridge) {
        self.eventBridge = eventBridge
        super.init(target: nil, action: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // Only the hosting views' recognizers: they have no action, so cancelling them calls none of the app's.
    static func recognizers(of view: NSView) -> [NSGestureRecognizer] {
        view.gestureRecognizers.filter { $0 is AppKitGestureRecognizer }
    }

    static func recognizers(under view: NSView) -> [NSGestureRecognizer] {
        recognizers(of: view) + view.subviews.flatMap { recognizers(under: $0) }
    }

    /// Ends the press in recognizers whose release went elsewhere.
    static func forgetPress(in recognizers: [NSGestureRecognizer]) {
        // Disabling cancels a recognizer that began; one still possible only forgets the press when it is reset.
        for recognizer in recognizers {
            recognizer.isEnabled = false
            recognizer.isEnabled = true
            recognizer.reset()
        }
    }

    private func sendInheritedPhase(_ phase: _GestureInputs.InheritedPhase) {
        guard lastInheritedPhase != phase else { return }
        eventBridge?.setInheritedPhase(phase)
        lastInheritedPhase = phase
    }

    private func sendEvent<E: EventType>(_ event: E, serial: Int) -> Bool {
        guard let eventBridge else { return false }
        let id = EventID(type: E.self, serial: serial)
        return eventBridge.send([id: event], source: self) == [id]
    }

    override func _updateForActiveEvents() {
        let currentState = state
        let phase: _GestureInputs.InheritedPhase
        if let lastState, currentState != lastState,
           lastState == .possible || lastState == .ended,
           state == .failed || state == .cancelled {
            phase = .active
        } else {
            phase = _hasUnmetFailureRequirements() ? [] : .failed
        }
        sendInheritedPhase(phase)
    }

    override func reset() {
        eventBridge?.reset(eventSource: self, resetForwardedEventDispatchers: false)
        lastState = nil
        lastInheritedPhase = nil
        platformViewOwnsMouse = false
        heldMouseDown = nil
        pressIsOpen = false
    }

    private func sendMouseEvent(_ event: NSEvent, phase: EventPhase, button: MouseEvent.Button) -> Bool {
        if phase == .began, event.clickCount == 1 {
            mouseSeed &+= 1
        }
        return sendEvent(MouseEvent(
            timestamp: Time(seconds: event.timestamp),
            button: button,
            phase: phase,
            location: .zero,
            globalLocation: globalLocation(of: event),
            modifiers: EventModifiers(event.modifierFlags)
        ), serial: mouseSeed)
    }

    private func globalLocation(of event: NSEvent) -> CGPoint {
        var location = event.locationInWindow
        if _SemanticFeature_v3.isEnabled {
            location.y = (view?.window?.frame.height ?? 0) - location.y
        }
        return location
    }

    /// The responder under a press, and whether a platform view there owns the mouse.
    private func hitResponder(for event: NSEvent) -> (responder: ResponderNode?, isPlatformView: Bool) {
        guard let host = view as? any HitTestingLeafPlatformView else { return (nil, false) }
        let point = globalLocation(of: event)
        return Update.perform {
            let hit = host.responderForHitTesting?.hitTest(globalPoint: point, radius: 1)
            if UnifiedHitTestingFeature.isEnabled {
                return (hit, (hit as? NSViewResponder)?.keepsMouseEvents(globalPoint: point) ?? false)
            }
            // Platform views have no responder then, so AppKit is asked what is under the press.
            guard let view else { return (hit, false) }
            let location = view.superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow
            guard let target = view.hitTest(location), target.handlesMouse(upTo: view) else { return (hit, false) }
            // Drawn views are transparent to AppKit, so what is above the one found has to be looked for.
            // What is hit can be above it without drawing anything.
            let isBelow = target.isCovered(at: event.locationInWindow, below: view)
                || hit?.isAbove(target, in: view) == true
            return (hit, !isBelow)
        }
    }

    override func mouseDown(with event: NSEvent) {
        // Something else took the release, so that press is given up without ending it.
        if pressIsOpen {
            Self.forgetPress(in: [self])
        }
        // Binding a gesture latches the mouse to the hosting view, and a drag or
        // release without its press must not bind one either.
        let hit = hitResponder(for: event)
        heldMouseDown = hit.isPlatformView ? event : nil
        platformViewOwnsMouse = hit.isPlatformView
        #if OPENSWIFTUI_DARLING
        // A Control click that shows a menu is not a press for the gestures.
        // The menu may be one of a view around this host, as around a scroll view.
        if event.modifierFlags.contains(.control), let view,
           sequence(first: view, next: \.superview).contains(where: { $0.menu(for: event) != nil }) {
            platformViewOwnsMouse = true
        }
        #endif
        guard !platformViewOwnsMouse else { return }
        takePress(event, hit.responder)
    }

    /// Takes a press that the platform view owning it passed on to the hosting view.
    func takeHeldPress(_ event: NSEvent) {
        guard heldMouseDown === event else { return }
        heldMouseDown = nil
        platformViewOwnsMouse = false
        takePress(event, hitResponder(for: event).responder)
    }

    private func takePress(_ event: NSEvent, _ responder: ResponderNode?) {
        // Before the gestures, whose actions may move the focus on.
        responder?.focusForClick()
        pressIsOpen = true
        let isTaken = sendMouseEvent(event, phase: .began, button: .primary)
        takenMouseDown = isTaken ? event : nil
        if isTaken, let view {
            event.window?._latchView(view, for: event)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard !platformViewOwnsMouse else { return }
        _ = sendMouseEvent(event, phase: .active, button: .primary)
    }

    override func mouseUp(with event: NSEvent) {
        heldMouseDown = nil
        pressIsOpen = false
        let owned = platformViewOwnsMouse
        platformViewOwnsMouse = false
        guard !owned else { return }
        _ = sendMouseEvent(event, phase: .ended, button: .primary)
    }

    override func rightMouseDown(with event: NSEvent) {
        _ = sendMouseEvent(event, phase: .began, button: .secondary)
    }

    override func rightMouseDragged(with event: NSEvent) {
        _ = sendMouseEvent(event, phase: .active, button: .secondary)
    }

    override func rightMouseUp(with event: NSEvent) {
        _ = sendMouseEvent(event, phase: .ended, button: .secondary)
    }

    override func otherMouseDown(with event: NSEvent) {
        _ = sendMouseEvent(event, phase: .began, button: .other(event.buttonNumber))
    }

    override func otherMouseDragged(with event: NSEvent) {
        _ = sendMouseEvent(event, phase: .active, button: .other(event.buttonNumber))
    }

    override func otherMouseUp(with event: NSEvent) {
        _ = sendMouseEvent(event, phase: .ended, button: .other(event.buttonNumber))
    }

    private func sendMagnifyEvent(_ event: NSEvent) -> Bool {
        if event.phase == .began {
            magnifySeed &+= 1
            accumulatedMagnification = 1
        }
        defer { accumulatedMagnification += event.magnification }
        guard let phase = EventPhase(event.phase) else { return false }
        return sendEvent(MagnifyEvent(
            timestamp: Time(seconds: event.timestamp),
            phase: phase,
            binding: nil,
            globalLocation: globalLocation(of: event),
            scaleDelta: event.magnification,
            initialScale: accumulatedMagnification
        ), serial: magnifySeed)
    }

    override func magnify(with event: NSEvent) {
        _ = sendMagnifyEvent(event)
    }

    private func sendRotateEvent(_ event: NSEvent) -> Bool {
        if event.phase == .began {
            rotateSeed &+= 1
            accumulatedRotation = .zero
        }
        let delta = Angle.degrees(-Double(event.rotation))
        defer { accumulatedRotation.animatableData += delta.animatableData }
        guard let phase = EventPhase(event.phase) else { return false }
        return sendEvent(RotateEvent(
            timestamp: Time(seconds: event.timestamp),
            phase: phase,
            binding: nil,
            globalLocation: globalLocation(of: event),
            angleDelta: delta,
            initialAngle: accumulatedRotation
        ), serial: rotateSeed)
    }

    override func rotate(with event: NSEvent) {
        _ = sendRotateEvent(event)
    }
}

// MARK: - AppKitGestureRecognizer + EventBindingSource

extension AppKitGestureRecognizer: EventBindingSource {
    func attach(to eventBridge: EventBindingBridge) {
        self.eventBridge = eventBridge
    }

    func didUpdate(phase: GesturePhase<Void>, in eventBridge: EventBindingBridge) {
        let newState: State
        switch (phase, state) {
        case (.active, .possible): newState = .began
        case (.active, .began), (.active, .changed): newState = .changed
        case (.ended, .possible), (.ended, .began), (.ended, .changed): newState = .ended
        case (.failed, .possible): newState = .failed
        case (.failed, .began), (.failed, .changed): newState = .cancelled
        default: return
        }
        state = newState
        lastState = newState
    }

    func didUpdate(gestureCategory: GestureCategory, in eventBridge: EventBindingBridge) {
        self.gestureCategory = gestureCategory
    }
}

// MARK: - ResponderNode + platform views

extension ResponderNode {
    /// Whether this responder is in front of the platform view of `target`, and not one around it.
    fileprivate func isAbove(_ target: NSView, in host: NSView) -> Bool {
        // The outermost representable below `host` is the one with a responder in the same tree.
        let views = Swift.sequence(first: target, next: \.superview).prefix { $0 !== host }
        guard let place = views.compactMap({ ($0 as? any AnyPlatformViewHost)?.placeResponder }).last else {
            return false
        }
        // For a responder around the view both branches below are the same child.
        let path = Array(place.sequence)
        var branch = self
        while let parent = branch.nextResponder {
            if let index = path.firstIndex(where: { $0 === parent }) {
                // Children are in drawing order.
                let children = (parent as? ViewResponder)?.children ?? []
                guard let own = children.firstIndex(where: { $0 === branch }),
                      let other = children.firstIndex(where: { $0 === path[index - 1] })
                else { return false }
                return own > other
            }
            branch = parent
        }
        return false
    }
}

// MARK: - EventPhase + NSEvent.Phase

extension EventPhase {
    fileprivate init?(_ phase: NSEvent.Phase) {
        switch phase {
        case .began: self = .began
        case .stationary, .changed: self = .active
        case .ended: self = .ended
        case .cancelled: self = .failed
        default: return nil
        }
    }
}
#endif
