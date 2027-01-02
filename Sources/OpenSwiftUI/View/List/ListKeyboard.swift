// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Dispatch
import Foundation
import OpenSwiftUICore

/// What a list keeps between updates for its keyboard commands.
final class ListKeyboardState<Value: Hashable> {
    weak var responder: NSView?
    /// The row the arrows move from.
    var cursor: Value?

    @MainActor
    func click(_ value: Value) {
        cursor = value
        guard let responder, let window = responder.window else { return }
        // Asking again would take the focus from what a double click's action gave it to.
        guard window.firstResponder !== responder else { return }
        // A text field or another control in a row keeps the focus it took from this click.
        if let event = NSApplication.shared.currentEvent, event.type == .leftMouseUp,
           let content = window.contentView {
            let point = content.superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow
            let hit = content.hitTest(point)
            if hit is NSControl || hit is NSText { return }
        }
        DispatchQueue.main.async {
            if responder.window === window { window.makeFirstResponder(responder) }
        }
    }
}

/// Delete, Return and the up and down arrows for a list with a selection.
struct ListKeyboard<Value: Hashable>: ViewModifier {
    @Environment(\.appKitDeleteAction) var deleteCommand
    @Environment(\.appKitExitAction) var exitCommand
    @Environment(\.isEnabled) var isEnabled
    @Environment(\.focusRequest) var focusRequest
    /// The selectable rows, in display order.
    let rows: [(value: Value, content: _VariadicView.Children.Element)]
    let selection: ListSelection<Value>
    let anchor: Binding<Value?>
    /// Whether the keys go to the list: it has the focus, in the key window.
    let isFocused: Binding<Bool>
    let state: ListKeyboardState<Value>
    let primaryAction: ((Set<Value>) -> Void)?

    func body(content: Content) -> some View {
        // `focused` on the list is the list's to claim. What is in a row only reports to it.
        let claims = selection.isSelectable && isEnabled
        return content
            .environment(\.focusRequest, claims ? nil : focusRequest)
            .transformEnvironment(\.focusObservers) { observers in
                // GUESS: that focus in a row counts as focus of the list.
                if claims, let focusRequest {
                    observers.append(focusRequest)
                }
            }
            .background {
                if selection.isSelectable {
                    ListKeyResponder(
                        didMake: { state.responder = $0 },
                        focus: { isFocused.wrappedValue = $0 },
                        delete: isEnabled ? { delete(from: selection) } : nil,
                        move: isEnabled ? { move(selection, by: $0, extending: $1) } : nil,
                        activate: isEnabled ? { activate(selection) } : nil,
                        exit: isEnabled ? exitCommand : nil
                    )
                }
            }
    }

    /// Returns false when there is nothing to do, so that the key is passed on.
    private func delete(from selection: ListSelection<Value>) -> Bool {
        if let deleteCommand { deleteCommand(); return true }
        var owners: [Value: Int?] = [:]
        // One ForEach only: its action can move the rows of the others.
        var first: DeleteInteraction?
        for (value, row) in rows where selection.contains(value) {
            // Two ForEach with one value: which row is selected is not known, so none is deleted.
            let owner = row[DynamicViewContentIDTraitKey.self]
            guard owners[value, default: owner] == owner else { return false }
            owners.updateValue(owner, forKey: value)
            guard !row[IsDeleteDisabledTraitKey.self],
                  let action = row[OnDeleteTraitKey.self] ?? row[OnDeleteDefaultTraitKey.self],
                  let offset = row[DynamicViewContentOffsetTraitKey.self],
                  let contentID = row[DynamicViewContentIDTraitKey.self]
            else { continue }
            var interaction = first ?? DeleteInteraction(contentID: contentID, indexSet: [], onDelete: action)
            if interaction.contentID == contentID {
                interaction.indexSet.insert(offset)
            }
            first = interaction
        }
        guard let first else { return false }
        // Before the action: a row that takes a deleted row's ID must not be selected.
        selection.clear()
        // Not delete(), which waits for the end of an update that may be running.
        first.onDelete?(first.indexSet)
        return true
    }

    private func activate(_ selection: ListSelection<Value>) -> Bool {
        let values = selection.values
        guard let primaryAction, !values.isEmpty else { return false }
        primaryAction(values)
        return true
    }

    private func move(_ selection: ListSelection<Value>, by step: Int, extending: Bool) -> Bool {
        let values = rows.map(\.value)
        guard !values.isEmpty else { return false }
        let selected = values.indices.filter { selection.contains(values[$0]) }
        let cursor = state.cursor.flatMap { selection.contains($0) ? values.firstIndex(of: $0) : nil }
        let from = cursor ?? (step < 0 ? selected.first : selected.last)
        let next = from.map { min(max($0 + step, 0), values.count - 1) } ?? (step < 0 ? values.count - 1 : 0)
        let pivot = anchor.wrappedValue.flatMap { selection.contains($0) ? $0 : nil }
        state.cursor = values[next]
        anchor.wrappedValue = selection.click(
            values[next], rows: values, anchor: pivot ?? from.map { values[$0] },
            extending: extending, toggling: false
        )
        return true
    }
}

private struct ListKeyResponder: NSViewRepresentable, NonDrawingPlatformView {
    var didMake: (NSView) -> Void
    var focus: (Bool) -> Void
    var delete: (() -> Bool)?
    var move: ((Int, Bool) -> Bool)?
    var activate: (() -> Bool)?
    var exit: (() -> Void)?

    func makeNSView(context: Context) -> ListKeyView { ListKeyView() }

    func updateNSView(_ view: ListKeyView, context: Context) {
        view.keyPressHandlers = context.environment.keyPressHandlers
        didMake(view)
        view.focus = focus
        view.configure(delete: delete, move: move, activate: activate, exit: exit)
        view.focusBinding.configure(context.environment.observedFocusRequest)
    }

    static func dismantleNSView(_ view: ListKeyView, coordinator: ()) {
        view.keyPressHandlers = []
        view.loseFocus()
        view.configure(delete: nil, move: nil, activate: nil, exit: nil)
        view.focusBinding.configure(nil)
    }
}

final class ListKeyView: NSView {
    var keyPressHandlers: [KeyPress.Handler] = []
    private var delete: (() -> Bool)?
    private var move: ((Int, Bool) -> Bool)?
    private var activate: (() -> Bool)?
    private var exit: (() -> Void)?
    var focus: ((Bool) -> Void)?
    private var isFocused = false

    /// What `focused` on the list reads and sets.
    lazy var focusBinding = AppKitFocusBinding(view: self) { [weak self] in self?.holdsRowFocus == true }

    private var holdsRowFocus: Bool {
        // The geometry alone would count views around a long list: its document is not clipped here.
        guard let view = window?.firstResponder as? NSView, view !== self,
              let scrollView = enclosingScrollView, view.isDescendant(of: scrollView)
        else { return false }
        // A field editor can be wider than its field: its clip view is what shows.
        let shown = view.superview as? NSClipView ?? view
        return bounds.contains(convert(shown.bounds, from: shown))
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.removeObserver(self, name: name, object: nil)
            if let window {
                center.addObserver(self, selector: #selector(focusMayChange), name: name, object: window)
            }
        }
        focusMayChange()
        focusBinding.scheduleUpdate()
    }

    /// The list may go on with another view, which starts without the focus.
    func loseFocus() {
        let focus = focus
        self.focus = nil
        if isFocused { onNextMainRunLoop { focus?(false) } }
    }

    override func becomeFirstResponder() -> Bool {
        focusMayChange()
        focusBinding.reportFocus(true)
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        focusMayChange()
        focusBinding.reportFocus(false)
        return super.resignFirstResponder()
    }

    // Later: the window has its new first responder only after these calls, and views may be updating now.
    @objc private func focusMayChange() {
        onNextMainRunLoop { [weak self] in
            guard let self else { return }
            let focused = window.map { $0.isKeyWindow && $0.firstResponder === self } ?? false
            guard focused != isFocused else { return }
            isFocused = focused
            focus?(focused)
        }
    }

    // The Darling SDK imports this Objective-C selector as a method.
    #if OPENSWIFTUI_DARLING
    override func acceptsFirstResponder() -> Bool { delete != nil }
    #else
    override var acceptsFirstResponder: Bool { delete != nil }
    #endif

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(
        delete: (() -> Bool)?, move: ((Int, Bool) -> Bool)?, activate: (() -> Bool)?, exit: (() -> Void)?
    ) {
        self.delete = delete
        self.move = move
        self.activate = activate
        self.exit = exit
        if delete == nil, let window, window.firstResponder === self {
            DispatchQueue.main.async {
                if window.firstResponder === self { window.makeFirstResponder(nil) }
            }
        }
    }

    /// Applies pending state changes, so that the closures see the rows as they are now:
    /// the run loop may not have updated the views since the last key.
    private func updateRows() {
        RunLoop.flushObservers()
        window?.layoutIfNeeded()
    }

    @objc(delete:)
    func performDeleteCommand(_ sender: Any?) {
        updateRows()
        if delete?() != true {
            _ = nextResponder?.tryToPerform(#selector(performDeleteCommand(_:)), with: sender)
        }
    }

    override func keyDown(with event: NSEvent) {
        updateRows()
        if keyPressHandlers.handle(event) { return }
        if event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            let handled: Bool? = switch event.charactersIgnoringModifiers {
            case "\u{8}", "\u{7f}", "\u{f728}": delete?()
            case "\u{f700}": move?(-1, event.modifierFlags.contains(.shift))
            case "\u{f701}": move?(1, event.modifierFlags.contains(.shift))
            // Return and the keypad's Enter.
            // GUESS: that they run the primary action has not been verified.
            case "\r", "\u{3}": activate?()
            case "\u{1b}" where !event.modifierFlags.contains(.shift): exit.map { $0(); return true }
            default: nil
            }
            if handled == true { return }
        }
        super.keyDown(with: event)
    }

    override func keyUp(with event: NSEvent) {
        updateRows()
        if !keyPressHandlers.handle(event) {
            super.keyUp(with: event)
        }
    }
}
#endif
