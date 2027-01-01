// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import OpenSwiftUICore

@available(OpenSwiftUI_v6_0, *)
extension View {
    /// Adds an action to perform when the user presses or releases modifier keys while the view's window is key.
    ///
    /// - Parameters:
    ///   - mask: The modifier keys the action is called for. The `old` and `new` states passed to the action
    ///     contain only these keys, and the action is not called when they did not change.
    ///   - initial: Whether the action is also called once when the view appears, with an empty `old` state and
    ///     the modifier keys that are down as the `new` state.
    ///   - action: The action to perform.
    nonisolated public func onModifierKeysChanged(
        mask: EventModifiers = .all,
        initial: Bool = true,
        _ action: @escaping (_ old: EventModifiers, _ new: EventModifiers) -> Void
    ) -> some View {
        background(ModifierKeysObserver(mask: mask, initial: initial, action: action))
    }
}

private struct ModifierKeysObserver: NSViewRepresentable, NonDrawingPlatformView {
    var mask: EventModifiers
    var initial: Bool
    var action: (EventModifiers, EventModifiers) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = ObserverView(frame: .zero)
        context.coordinator.view = view
        context.coordinator.configure(self)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.configure(self)
    }

    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        coordinator.stop()
    }

    /// Invisible, so it must not be hit.
    private final class ObserverView: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    final class Coordinator {
        weak var view: NSView?
        private var mask: EventModifiers = .all
        private var action: ((EventModifiers, EventModifiers) -> Void)?
        private var monitor: Any?
        private var current: EventModifiers = []
        private var started = false

        @MainActor
        func configure(_ observer: ModifierKeysObserver) {
            mask = observer.mask
            action = observer.action
            guard !started else { return }
            started = true
            current = EventModifiers(NSEvent.modifierFlags).intersection(mask)
            monitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
                self?.flagsChanged(event)
                return event
            }
            if observer.initial {
                observer.action([], current)
            }
        }

        @MainActor
        private func flagsChanged(_ event: NSEvent) {
            guard let window = view?.window, event.window == nil || event.window === window else { return }
            let new = EventModifiers(event.modifierFlags).intersection(mask)
            guard new != current else { return }
            let old = current
            current = new
            action?(old, new)
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            started = false
        }

        deinit {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
    }
}
#endif
