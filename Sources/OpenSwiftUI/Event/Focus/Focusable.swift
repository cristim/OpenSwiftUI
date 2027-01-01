// Copyright (C) 2026 Lubos Dolezel

@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

#if os(macOS)
import AppKit
import Dispatch
import OpenAttributeGraphShims
#endif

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
        // An observer of the same `FocusState` would overwrite the value that the request sets.
        let observers = focusObservers.filter { $0.location != request?.location }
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
        modifier(FocusableModifier(isFocusable: isFocusable, interactions: .automatic))
        #else
        self
        #endif
    }
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Controls whether this view can accept keyboard focus, and for which interactions.
    nonisolated public func focusable(_ isFocusable: Bool = true, interactions: FocusInteractions) -> some View {
        #if os(macOS)
        modifier(FocusableModifier(isFocusable: isFocusable, interactions: interactions))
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
enum FullKeyboardAccess {
    // Tests replace this: a process cannot switch the system setting.
    nonisolated(unsafe) static var isEnabled: () -> Bool = {
        MainActor.assumeIsolated { NSApplication.shared.isFullKeyboardAccessEnabled }
    }
}

@MainActor
final class AppKitFocusBinding {
    // Set during construction and read only by main-actor methods.
    nonisolated(unsafe) private weak var view: NSView?
    private var request: FocusRequest?
    private var exitAction: (() -> Void)?
    /// Takes a `FocusState` request although the view does not accept first responder.
    var takesRequestedFocusOnly = false
    /// Whether a view inside this one has the focus, which this view then leaves there.
    private let holdsFocusWithin: (@MainActor () -> Bool)?

    nonisolated init(view: NSView, holdsFocusWithin: (@MainActor () -> Bool)? = nil) {
        self.view = view
        self.holdsFocusWithin = holdsFocusWithin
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
            // A view that a toolbar moves gets its focus back from the move itself, if the request still stands.
            guard (view as? ToolbarFocusKeeping)?.movesToNewToolbar != true else { return }
            if self.wantsFocus(view) {
                self.takeFocus(rechecks: true)
            } else if dismiss, self.hasFocus {
                window.makeFirstResponder(nil)
            }
        }
    }

    private func wantsFocus(_ view: NSView) -> Bool {
        #if OPENSWIFTUI_DARLING
        let acceptsFocus = takesRequestedFocusOnly || view.acceptsFirstResponder()
        #else
        let acceptsFocus = takesRequestedFocusOnly || view.acceptsFirstResponder
        #endif
        return acceptsFocus && request?.matches() == true
    }

    private func takeFocus(rechecks: Bool) {
        guard let view, let window = view.window, wantsFocus(view), !hasFocus else { return }
        if holdsFocusWithin?() != true {
            window.makeFirstResponder(view)
        } else if rechecks {
            // A view inside that loses its request in this update gives up the focus in a block
            // that is already queued, so look once more after it.
            DispatchQueue.main.async { [weak self] in self?.takeFocus(rechecks: false) }
        }
    }

    nonisolated func reportFocus(_ focused: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            // A moving view has the focus it took only once the move gives it back; the move reports a loss.
            let isMoving = (self.view as? ToolbarFocusKeeping)?.movesToNewToolbar == true
            guard self.hasFocus == focused || (focused && isMoving) else { return }
            self.request?.update(focused)
        }
    }

    /// Whether there is a request, and it asks for the focus to be elsewhere.
    nonisolated var isDeclined: Bool {
        MainActor.assumeIsolated { request.map { !$0.matches() } ?? false }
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
    @Environment(\.appKitDeleteAction) private var deleteAction
    @Environment(\.appKitExitAction) private var exitAction
    @Environment(\.focusEffectDisabled) private var focusEffectDisabled
    @FocusState private var focused: Bool
    @State private var target = FocusTarget()
    var isFocusable: Bool
    var interactions: FocusInteractions

    func body(content: Content) -> some View {
        let isFocused = focused
        // An observer of this view's own responder only: focus inside the content is not this view's.
        let observer = $focused.focusRequest(matching: true)
        return content
            .modifier(FocusableContentModifier(target: target))
            .transformEnvironment(\.isFocused) { value in
                if isFocusable {
                    value = isFocused
                }
            }
            .background {
                FocusResponder(
                    target: target,
                    isFocusable: isFocusable,
                    interactions: interactions,
                    deleteAction: deleteAction,
                    exitAction: exitAction,
                    focusEffectDisabled: focusEffectDisabled
                )
                .transformEnvironment(\.focusObservers) { observers in
                    if let observer {
                        observers.append(observer)
                    }
                }
            }
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct FocusResponder: NSViewRepresentable, NonDrawingPlatformView {
    var target: FocusTarget
    var isFocusable: Bool
    var interactions: FocusInteractions
    var deleteAction: (() -> Void)?
    var exitAction: (() -> Void)?
    var focusEffectDisabled: Bool

    static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs) {
        inputs.preferences.keys = PreferenceKeys()
    }

    func makeNSView(context: Context) -> ResponderView {
        ResponderView()
    }

    func updateNSView(_ view: ResponderView, context: Context) {
        // Observe enablement in the native update so an environment-only
        // change invalidates the responder even when its view value is reused.
        let enabled = context.environment.isEnabled
        target.view = view
        view.keyPressHandlers = context.environment.keyPressHandlers
        view.configure(
            isFocusable: isFocusable && enabled,
            interactions: interactions,
            request: context.environment.observedFocusRequest,
            deleteAction: enabled ? deleteAction : nil,
            exitAction: enabled ? exitAction : nil,
            focusEffectDisabled: focusEffectDisabled
        )
    }

    static func dismantleNSView(_ view: ResponderView, coordinator: ()) {
        view.keyPressHandlers = []
        view.configure(
            isFocusable: false,
            interactions: [],
            request: nil,
            deleteAction: nil,
            exitAction: nil,
            focusEffectDisabled: false
        )
    }

    final class ResponderView: NSView {
        private var isFocusable = false
        private var interactions: FocusInteractions = []
        private var deleteAction: (() -> Void)?
        private var disablesFocusEffect = false
        private lazy var focus = AppKitFocusBinding(view: self)
        var keyPressHandlers: [KeyPress.Handler] = []

        // The Darling SDK imports this Objective-C selector as a method.
        #if OPENSWIFTUI_DARLING
        override func acceptsFirstResponder() -> Bool { acceptsKeyboardFocus }
        #else
        override var acceptsFirstResponder: Bool { acceptsKeyboardFocus }
        #endif

        // Asked each time: the keyboard access setting can change while the view exists.
        private var acceptsKeyboardFocus: Bool {
            guard isFocusable else { return false }
            if interactions.contains(.edit) || interactions.contains(.navigate) {
                return true
            }
            return interactions.contains(.activate) && FullKeyboardAccess.isEnabled()
        }

        /// Only `edit` lets a click focus the view, whatever the keyboard access setting is.
        var acceptsClickFocus: Bool {
            isFocusable && interactions.contains(.edit)
        }

        // The content gets the click, and its responders lead here: see `FocusableContentResponder`.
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
            if keyPressHandlers.handle(event) { return }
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

        override func keyUp(with event: NSEvent) {
            if !keyPressHandlers.handle(event) {
                super.keyUp(with: event)
            }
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
            interactions: FocusInteractions,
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
            if self.isFocusable != isFocusable || self.interactions != interactions {
                self.isFocusable = isFocusable
                self.interactions = interactions
                window?.recalculateKeyViewLoop()
            }
            focus.takesRequestedFocusOnly = isFocusable && interactions.isEmpty
            focus.configure(request, relinquish: !isFocusable, exitAction: isFocusable ? exitAction : nil)
        }
    }
}

// MARK: - Focus by a click

/// The view that takes the focus of a `focusable` view, for the responders of its content.
@available(OpenSwiftUI_v1_0, *)
@MainActor
private final class FocusTarget {
    weak var view: FocusResponder.ResponderView?

    nonisolated init() {}
}

/// Leads from the content of a `focusable` view to what takes its focus.
@available(OpenSwiftUI_v1_0, *)
private final class FocusableContentResponder: DefaultLayoutViewResponder {
    var target: FocusTarget?
}

@available(OpenSwiftUI_v1_0, *)
private struct FocusableContentModifier: MultiViewModifier, PrimitiveViewModifier {
    var target: FocusTarget

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        var outputs = body(_Graph(), inputs)
        guard inputs.preferences.requiresViewResponders else {
            return outputs
        }
        outputs.preferences.viewResponders = Attribute(FocusableContentResponderFilter(
            target: modifier.value[offset: { .of(&$0.target) }],
            children: .init(outputs.preferences.viewResponders),
            responder: FocusableContentResponder(inputs: inputs)
        ))
        return outputs
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct FocusableContentResponderFilter: StatefulRule {
    @Attribute var target: FocusTarget
    @OptionalAttribute var children: [ViewResponder]?
    let responder: FocusableContentResponder

    typealias Value = [ViewResponder]

    func updateValue() {
        responder.target = target
        if let (children, changed) = $children?.changedValue(), changed {
            responder.children = children
        }
        if !hasValue {
            value = [responder]
        }
    }
}

extension ResponderNode {
    /// Focuses the innermost `focusable` view around a clicked responder that takes focus from a click.
    func focusForClick() {
        // AppKit sends events on the main thread.
        MainActor.assumeIsolated {
            for case let responder as FocusableContentResponder in sequence {
                guard let view = responder.target?.view, view.acceptsClickFocus else { continue }
                if let window = view.window, window.firstResponder !== view {
                    window.makeFirstResponder(view)
                }
                return
            }
        }
    }
}
#endif

// MARK: - FocusableOptions

/// Options of `focusable(_:options:)`, which Xcode 26 imports.
@available(OpenSwiftUI_v5_0, *)
public struct FocusableOptions: OptionSet, Sendable {
    // The bit values of the members below are those that SwiftUI's own getters return on macOS 27.3.
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static var fromMouse: FocusableOptions { .init(rawValue: 1 << 0) }

    public static var platformItemDrawsFocusRingMask: FocusableOptions { .init(rawValue: 1 << 2) }
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Controls whether this view can accept keyboard focus. The options are not acted on: what they change on
    /// macOS is not documented.
    nonisolated public func focusable(_ isFocusable: Bool, options: FocusableOptions) -> some View {
        focusable(isFocusable)
    }
}
