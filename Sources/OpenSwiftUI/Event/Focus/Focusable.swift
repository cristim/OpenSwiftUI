// Copyright (C) 2026 Lubos Dolezel

import OpenSwiftUICore

#if os(macOS)
import AppKit
import Dispatch
#endif

struct FocusRequest {
    let location: ObjectIdentifier
    let value: AnyHashable
    let requested: Bool
    let matches: () -> Bool
    let update: (Bool) -> Void

    func hasSameTarget(as other: FocusRequest?) -> Bool {
        guard let other else { return false }
        return location == other.location && value == other.value
    }
}

private struct FocusRequestKey: EnvironmentKey {
    static var defaultValue: FocusRequest? { nil }
}

private struct FocusObserversKey: EnvironmentKey {
    static var defaultValue: [FocusRequest] { [] }
}

extension EnvironmentValues {
    var focusRequest: FocusRequest? {
        get { self[FocusRequestKey.self] }
        set { self[FocusRequestKey.self] = newValue }
    }

    /// Focus bindings of containing views. `focused` on a view inside does not replace them.
    var focusObservers: [FocusRequest] {
        get { self[FocusObserversKey.self] }
        set { self[FocusObserversKey.self] = newValue }
    }

    /// The request a focus target serves: its own, which also reports to the observers.
    var observedFocusRequest: FocusRequest? {
        let request = focusRequest
        let observers = focusObservers
        guard let first = observers.first else { return request }
        return FocusRequest(
            location: request?.location ?? first.location,
            value: request?.value ?? first.value,
            requested: request?.requested ?? false,
            matches: { request?.matches() ?? false },
            update: { focused in
                request?.update(focused)
                observers.forEach { $0.update(focused) }
            }
        )
    }
}

@available(OpenSwiftUI_v3_0, *)
@available(iOS 17.0, macCatalyst 17.0, *)
extension View {
    /// Controls whether this view can accept keyboard focus.
    nonisolated public func focusable(_ isFocusable: Bool = true) -> some View {
        #if os(macOS)
        modifier(FocusableModifier(isFocusable: isFocusable))
        #else
        self
        #endif
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Reads and sets this view's focus through a Boolean binding.
    nonisolated public func focused(_ binding: FocusState<Bool>.Binding) -> some View {
        environment(\.focusRequest, binding.focusRequest(matching: true))
    }

    /// Associates this view with a value in a shared focus state.
    nonisolated public func focused<Value: Hashable>(
        _ binding: FocusState<Value>.Binding,
        equals value: Value
    ) -> some View {
        environment(\.focusRequest, binding.focusRequest(matching: value))
    }
}

#if os(macOS)
@MainActor
final class AppKitFocusBinding {
    // Set during construction and read only by main-actor methods.
    nonisolated(unsafe) private weak var view: NSView?
    private var request: FocusRequest?
    private var exitAction: (() -> Void)?

    nonisolated init(view: NSView) {
        self.view = view
    }

    func configure(_ request: FocusRequest?, relinquish: Bool = false, exitAction: (() -> Void)? = nil) {
        self.exitAction = exitAction
        let previous = self.request
        let targetChanged = previous.map { !$0.hasSameTarget(as: request) } ?? (request != nil)
        let requestChanged = previous?.requested != request?.requested
        self.request = request
        if hasFocus, targetChanged {
            DispatchQueue.main.async { previous?.update(false) }
            if request != nil {
                reportFocus(true)
            }
        }
        if targetChanged || requestChanged || relinquish {
            let dismiss = relinquish || (previous?.requested == true && request?.requested == false)
            scheduleUpdate(dismiss: dismiss)
        }
    }

    nonisolated func scheduleUpdate(dismiss: Bool = false) {
        // AppKit may synchronously call focus observers while switching
        // responders. Make that change after the view graph finishes updating.
        DispatchQueue.main.async { [weak self] in
            guard let self, let view = self.view, let window = view.window else { return }
            #if OPENSWIFTUI_DARLING
            let acceptsFocus = view.acceptsFirstResponder()
            #else
            let acceptsFocus = view.acceptsFirstResponder
            #endif
            if acceptsFocus, self.request?.matches() == true {
                if !self.hasFocus {
                    window.makeFirstResponder(view)
                }
            } else if dismiss, self.hasFocus {
                window.makeFirstResponder(nil)
            }
        }
    }

    nonisolated func reportFocus(_ focused: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.hasFocus == focused else { return }
            self.request?.update(focused)
        }
    }

    nonisolated var hasExitAction: Bool {
        MainActor.assumeIsolated { hasFocus && exitAction != nil }
    }

    nonisolated func handleExitCommand(_ selector: Selector) -> Bool {
        guard selector == NSSelectorFromString("cancelOperation:") else { return false }
        // AppKit sends responder commands on the main thread.
        return MainActor.assumeIsolated {
            guard hasFocus, let exitAction else { return false }
            exitAction()
            return true
        }
    }

    private var hasFocus: Bool {
        guard let view, let responder = view.window?.firstResponder else { return false }
        return responder === view || responder === (view as? NSControl)?.currentEditor()
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct FocusableModifier: ViewModifier {
    @Environment(\.observedFocusRequest) private var request
    @Environment(\.appKitDeleteAction) private var deleteAction
    @Environment(\.appKitExitAction) private var exitAction
    @Environment(\.focusEffectDisabled) private var focusEffectDisabled
    var isFocusable: Bool

    func body(content: Content) -> some View {
        content.background {
            FocusResponder(
                isFocusable: isFocusable,
                request: request,
                deleteAction: deleteAction,
                exitAction: exitAction,
                focusEffectDisabled: focusEffectDisabled
            )
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct FocusResponder: NSViewRepresentable {
    var isFocusable: Bool
    var request: FocusRequest?
    var deleteAction: (() -> Void)?
    var exitAction: (() -> Void)?
    var focusEffectDisabled: Bool

    func makeNSView(context: Context) -> ResponderView {
        ResponderView()
    }

    func updateNSView(_ view: ResponderView, context: Context) {
        // Observe enablement in the native update so an environment-only
        // change invalidates the responder even when its view value is reused.
        let enabled = context.environment.isEnabled
        view.configure(
            isFocusable: isFocusable && enabled,
            request: request,
            deleteAction: enabled ? deleteAction : nil,
            exitAction: enabled ? exitAction : nil,
            focusEffectDisabled: focusEffectDisabled
        )
    }

    static func dismantleNSView(_ view: ResponderView, coordinator: ()) {
        view.configure(
            isFocusable: false,
            request: nil,
            deleteAction: nil,
            exitAction: nil,
            focusEffectDisabled: false
        )
    }

    final class ResponderView: NSView {
        private var isFocusable = false
        private var deleteAction: (() -> Void)?
        private var disablesFocusEffect = false
        private lazy var focus = AppKitFocusBinding(view: self)

        // The Darling SDK imports this Objective-C selector as a method.
        #if OPENSWIFTUI_DARLING
        override func acceptsFirstResponder() -> Bool { isFocusable }
        #else
        override var acceptsFirstResponder: Bool { isFocusable }
        #endif

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override var focusRingMaskBounds: NSRect { disablesFocusEffect ? .zero : bounds }

        override func drawFocusRingMask() {
            if !disablesFocusEffect {
                NSBezierPath(rect: bounds).fill()
            }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.recalculateKeyViewLoop()
            focus.scheduleUpdate()
        }

        override func becomeFirstResponder() -> Bool {
            guard isFocusable, super.becomeFirstResponder() else { return false }
            focus.reportFocus(true)
            if !disablesFocusEffect { setKeyboardFocusRingNeedsDisplay(bounds) }
            return true
        }

        override func resignFirstResponder() -> Bool {
            guard super.resignFirstResponder() else { return false }
            focus.reportFocus(false)
            if !disablesFocusEffect { setKeyboardFocusRingNeedsDisplay(bounds) }
            return true
        }

        override func keyDown(with event: NSEvent) {
            let modifiers = event.modifierFlags.intersection([.command, .control, .option])
            let key = event.charactersIgnoringModifiers
            if modifiers.isEmpty, !event.modifierFlags.contains(.shift), key == "\u{1b}", focus.hasExitAction {
                interpretKeyEvents([event])
                return
            }
            if modifiers.isEmpty, key == "\u{8}" || key == "\u{7f}" || key == "\u{f728}",
               invokeDeleteCommand() {
                return
            }
            super.keyDown(with: event)
        }

        override func doCommand(by selector: Selector) {
            if !focus.handleExitCommand(selector) {
                super.doCommand(by: selector)
            }
        }

        @objc(delete:)
        func performDeleteCommand(_ sender: Any?) {
            if !invokeDeleteCommand() {
                _ = nextResponder?.tryToPerform(#selector(performDeleteCommand(_:)), with: sender)
            }
        }

        private func invokeDeleteCommand() -> Bool {
            guard isFocusable, window?.firstResponder === self, let deleteAction else {
                return false
            }
            deleteAction()
            return true
        }

        @MainActor
        func configure(
            isFocusable: Bool,
            request: FocusRequest?,
            deleteAction: (() -> Void)?,
            exitAction: (() -> Void)?,
            focusEffectDisabled: Bool
        ) {
            self.deleteAction = deleteAction
            if self.disablesFocusEffect != focusEffectDisabled {
                self.disablesFocusEffect = focusEffectDisabled
                setKeyboardFocusRingNeedsDisplay(bounds)
            }
            if self.isFocusable != isFocusable {
                self.isFocusable = isFocusable
                window?.recalculateKeyViewLoop()
            }
            focus.configure(request, relinquish: !isFocusable, exitAction: isFocusable ? exitAction : nil)
        }
    }
}
#endif
