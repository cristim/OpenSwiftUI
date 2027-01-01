//
//  SearchModifiers.swift
//  OpenSwiftUI

#if os(macOS)
import AppKit
#endif
@_spi(ForOpenSwiftUIOnly) public import OpenSwiftUICore

/// The placement of a search field in a view hierarchy.
@available(OpenSwiftUI_v3_0, *)
public struct SearchFieldPlacement: Sendable {
    /// The display mode of a search field placed in a navigation bar drawer.
    public struct NavigationBarDrawerDisplayMode: Sendable {
        package enum Kind: Equatable, Hashable, Sendable {
            case automatic
            case always
        }

        package let kind: Kind

        private init(kind: Kind) {
            self.kind = kind
        }

        /// Displays the search field automatically based on scroll position and context.
        public static var automatic: NavigationBarDrawerDisplayMode {
            NavigationBarDrawerDisplayMode(kind: .automatic)
        }

        /// Always displays the search field in the navigation bar drawer.
        public static var always: NavigationBarDrawerDisplayMode {
            NavigationBarDrawerDisplayMode(kind: .always)
        }
    }

    package enum Role: Equatable, Sendable {
        case automatic
        case toolbar
        case navigationBarDrawer(NavigationBarDrawerDisplayMode.Kind)
    }

    package var role: Role

    package init(role: Role) {
        self.role = role
    }

    /// Places the search field automatically based on the surrounding context.
    public static var automatic: SearchFieldPlacement {
        SearchFieldPlacement(role: .automatic)
    }

    /// Places the search field in the toolbar.
    public static var toolbar: SearchFieldPlacement {
        SearchFieldPlacement(role: .toolbar)
    }

    /// Places the search field in the navigation bar drawer with automatic display behavior.
    public static var navigationBarDrawer: SearchFieldPlacement {
        navigationBarDrawer(displayMode: .automatic)
    }

    /// Places the search field in the navigation bar drawer with the specified display mode.
    public static func navigationBarDrawer(
        displayMode: NavigationBarDrawerDisplayMode
    ) -> SearchFieldPlacement {
        SearchFieldPlacement(role: .navigationBarDrawer(displayMode.kind))
    }
}

@available(OpenSwiftUI_v3_0, *)
struct SearchCompletionTraitKey: _ViewTraitKey {
    static var defaultValue: String? { nil }

    typealias Value = String?
}

@available(*, unavailable)
extension SearchCompletionTraitKey: Sendable {}

@available(OpenSwiftUI_v4_0, *)
struct SearchSuggestionsModifier<S: View>: ViewModifier {
    let suggestions: S

    nonisolated init(suggestions: S) {
        self.suggestions = suggestions
    }

    // Pass-through stub until native AppKit search UI renders suggestions.
    func body(content: Content) -> some View {
        content
    }
}

@available(OpenSwiftUI_v5_0, *)
struct SearchableEditableTokensModifier<C, T>: ViewModifier
where C: RandomAccessCollection, C: RangeReplaceableCollection, T: View, C.Element: Identifiable {
    let text: Binding<String>
    let editableTokens: Binding<C>
    let isPresented: Binding<Bool>
    let placement: SearchFieldPlacement
    let prompt: Text?
    let token: (Binding<C.Element>) -> T

    nonisolated init(
        text: Binding<String>,
        editableTokens: Binding<C>,
        isPresented: Binding<Bool>,
        placement: SearchFieldPlacement,
        prompt: Text?,
        token: @escaping (Binding<C.Element>) -> T
    ) {
        self.text = text
        self.editableTokens = editableTokens
        self.isPresented = isPresented
        self.placement = placement
        self.prompt = prompt
        self.token = token
    }

    // Only the text field is shown: the tokens are neither drawn nor editable yet.
    func body(content: Content) -> some View {
        content.modifier(
            SearchableTextModifier(text: text, isPresented: isPresented, placement: placement, prompt: prompt)
        )
    }
}

@available(OpenSwiftUI_v3_0, *)
nonisolated struct SearchableTextModifier: ViewModifier {
    let text: Binding<String>
    let isPresented: Binding<Bool>?
    let placement: SearchFieldPlacement
    let prompt: Text?
    @Environment(\.searchSubmitAction) private var submitAction
    @Environment(\.searchFocusRequest) private var focusRequest
    /// Stands in for `isPresented` where the app passes none.
    @State private var isPresentedByField = false

    init(
        text: Binding<String>,
        isPresented: Binding<Bool>? = nil,
        placement: SearchFieldPlacement,
        prompt: Text?
    ) {
        self.text = text
        self.isPresented = isPresented
        self.placement = placement
        self.prompt = prompt
    }

    @MainActor
    func body(content: Content) -> some View {
        #if os(macOS)
        // Read here, so that a change by the app updates the field.
        let isPresented = isPresented ?? $isPresentedByField
        let isActive = isPresented.wrappedValue
        // Only the content: a change to the item's environment would rebuild the field while the user types.
        // `searchFocused` binds the nearest searchable view, so one nested in the content gets no request.
        return content
            .environment(\.searchFocusRequest, nil)
            .modifier(SearchStateModifier(text: text, isPresented: isPresented))
            .toolbar {
                // isPresented tells whether searching is active; the field is there either way.
                // The id keeps the field's host, and so the field, when other toolbar items come and go.
                ToolbarItem(id: "openswiftui.search", placement: .automatic, showsByDefault: true) {
                    // GUESS: a fixed width, as a toolbar item takes the ideal size of its view.
                    AppKitSearchField(
                        text: text, prompt: prompt, onSubmit: submitAction, isPresented: isPresented, isActive: isActive,
                        focusRequest: focusRequest
                    )
                    .frame(width: 180)
                }
            }
        #else
        content
        #endif
    }
}

#if os(macOS)
private struct AppKitSearchField: NSViewRepresentable {
    @Binding var text: String
    let prompt: Text?
    let onSubmit: (() -> Void)?
    let isPresented: Binding<Bool>
    let isActive: Bool
    let focusRequest: FocusRequest?

    func makeNSView(context: Context) -> ActivatingSearchField {
        let view = ActivatingSearchField()
        // Darling declares the delegate as a pair of methods, macOS as a property.
        #if OPENSWIFTUI_DARLING
        view.setDelegate(context.coordinator)
        #else
        view.delegate = context.coordinator
        #endif
        // The action is sent for Return and for a click on the magnifier, not while the user types
        // or when the field loses focus.
        // Return that ends an input method's composition does not get here.
        view.sendsWholeSearchString = true
        (view.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = false
        view.target = context.coordinator
        view.action = #selector(Coordinator.submit(_:))
        return view
    }

    func updateNSView(_ view: ActivatingSearchField, context: Context) {
        let presented = isPresented
        context.coordinator.isPresented = presented
        view.onClick = { if !presented.wrappedValue { presented.wrappedValue = true } }
        view.isStillPresented = { presented.wrappedValue }
        view.onLeftDuringMove = { [weak view, coordinator = context.coordinator] in
            if let view { coordinator.endSearchIfLeftEmpty(view) }
        }
        view.isActive = isActive
        view.focus.configure(focusRequest)
        context.coordinator.text = $text
        context.coordinator.onSubmit = onSubmit
        let placeholder = prompt?.resolveString(in: context.environment) ?? ""
        if view.placeholderString != placeholder { view.placeholderString = placeholder }
        // A field that a toolbar moves has no editor either, yet keeps what was typed.
        if view.currentEditor() == nil, !view.movesToNewToolbar {
            if view.stringValue != text { view.stringValue = text }
        } else {
            // While the user types, `text` can be older than the field, as the toolbar is refreshed
            // after the binding has changed again. Outside the update the binding has the latest value.
            let text = $text
            DispatchQueue.main.async { [weak view] in
                view?.showWhileEditing(text.wrappedValue)
            }
        }
    }

    static func dismantleNSView(_ view: ActivatingSearchField, coordinator: Coordinator) {
        view.target = nil
        view.onClick = nil
        view.isStillPresented = nil
        view.onLeftDuringMove = nil
        view.focus.configure(nil)
        #if OPENSWIFTUI_DARLING
        view.setDelegate(nil)
        #else
        view.delegate = nil
        #endif
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: PlatformViewCoordinator {
        var text: Binding<String>
        var onSubmit: (() -> Void)?
        var isPresented: Binding<Bool>?

        init(text: Binding<String>) {
            self.text = text
        }

        @objc func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField, text.wrappedValue != field.stringValue else { return }
            if field.stringValue.isEmpty { (field as? ActivatingSearchField)?.noteEmptied() }
            text.wrappedValue = field.stringValue
        }

        // Not the field's `resignFirstResponder`: its editor is the first responder while the user types.
        @objc func controlTextDidEndEditing(_ notification: Notification) {
            guard let field = notification.object as? ActivatingSearchField, !field.movesToNewToolbar else { return }
            field.focus.reportFocus(false)
            // Leaving the empty field ends the search, measured on macOS 26.7.3; with text it goes on. macOS keeps
            // the editor after Return, so Darling's end of editing then does not count (empty field: not measured).
            guard !field.endedByReturn else { return }
            // Later, as editing can end during a view graph update, and the focus can come back at once.
            DispatchQueue.main.async { [weak self, weak field] in
                if let field { self?.endSearchIfLeftEmpty(field) }
            }
        }

        func endSearchIfLeftEmpty(_ field: ActivatingSearchField) {
            guard field.window != nil, field.currentEditor() == nil, text.wrappedValue.isEmpty,
                  isPresented?.wrappedValue == true
            else { return }
            isPresented?.wrappedValue = false
        }

        // Before Escape empties the field: `isPresented` is unset first, as on macOS 26.7.3.
        @objc(control:textView:doCommandBySelector:)
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if selector == #selector(NSResponder.cancelOperation(_:)),
               (control as? NSSearchField)?.stringValue.isEmpty == false, isPresented?.wrappedValue == true {
                isPresented?.wrappedValue = false
            }
            return false
        }

        @objc func submit(_ field: NSSearchField) {
            // The cancel button and Escape empty the field and send the action. Only emptying a text ends the
            // search: the magnifier, Return and Escape in an empty field are not measured and end nothing here.
            let emptied = field.stringValue.isEmpty
                && (!text.wrappedValue.isEmpty || (field as? ActivatingSearchField)?.justEmptied == true)
            if text.wrappedValue != field.stringValue { text.wrappedValue = field.stringValue }
            guard !field.stringValue.isEmpty else {
                if emptied, isPresented?.wrappedValue == true { isPresented?.wrappedValue = false }
                return
            }
            onSubmit?()
        }
    }
}

/// Takes the focus when search is presented and gives it up when search is dismissed.
private final class ActivatingSearchField: NSSearchField {
    var onClick: (() -> Void)?
    lazy var focus = AppKitFocusBinding(view: self)
    var isActive = false {
        didSet {
            guard isActive != oldValue else { return }
            focusChangePending = true
            scheduleFocusUpdate()
        }
    }
    // One request for each change: a field that only moves to another window leaves the focus alone.
    private var focusChangePending = false
    private(set) var endedByReturn = false
    // While a new toolbar takes the field: an end of editing then is not the person's.
    private(set) var movesToNewToolbar = false
    var isStillPresented: (() -> Bool)?
    var onLeftDuringMove: (() -> Void)?
    // Until the next turn, for an action that follows the change which emptied the field.
    private(set) var justEmptied = false

    func noteEmptied() {
        justEmptied = true
        DispatchQueue.main.async { [weak self] in self?.justEmptied = false }
    }

    func keepFocusThroughNewToolbar() -> () -> Void {
        movesToNewToolbar = true
        let selection = currentEditor()?.selectedRange
        return { [weak self] in
            guard let self else { return }
            movesToNewToolbar = false
            if let window, window.firstResponder === window, isStillPresented?() == true, !focus.isDeclined {
                window.makeFirstResponder(self)
            }
            // Focus selects the whole text, which the next letter would replace.
            if let editor = currentEditor() {
                if let selection {
                    // The app may have shortened the text during the move.
                    let length = editor.string.utf16.count
                    let location = min(selection.location, length)
                    let selected = min(selection.length, length - location)
                    editor.selectedRange = NSRange(location: location, length: selected)
                }
            } else {
                focus.reportFocus(false)
                onLeftDuringMove?()
            }
        }
    }

    // Read from the editor's notification: Darling's control does not pass the movement on to the delegate.
    override func textDidEndEditing(_ notification: Notification) {
        endedByReturn = notification.userInfo?["NSTextMovement"] as? Int == NSTextMovement.return.rawValue
        super.textDidEndEditing(notification)
    }

    // Deferred, as changing the first responder during a view graph update is not safe.
    private func scheduleFocusUpdate() {
        DispatchQueue.main.async { [weak self] in
            guard let self, focusChangePending, let window else { return }
            focusChangePending = false
            // During a move to a new toolbar, its restore decides about the focus.
            guard !movesToNewToolbar else { return }
            if isActive, currentEditor() == nil {
                window.makeFirstResponder(self)
            } else if !isActive, currentEditor() != nil {
                window.makeFirstResponder(nil)
            }
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if focusChangePending { scheduleFocusUpdate() }
        focus.scheduleUpdate()
    }

    // Focus by keyboard or `searchFocused` presents the search as a click does. Reported later, as the focus can
    // move during a view graph update.
    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        focus.reportFocus(true)
        DispatchQueue.main.async { [weak self] in
            // `isActive` means that the focus came from `isPresented` itself, which the app may have unset since.
            guard let self, !isActive, currentEditor() != nil else { return }
            onClick?()
        }
        return true
    }

    override func mouseDown(with event: NSEvent) {
        onClick?()
        super.mouseDown(with: event)
    }
}

private extension NSSearchField {
    /// Writes `value` unless an input method is composing, keeping the caret's distance from the end.
    func showWhileEditing(_ value: String) {
        guard stringValue != value, (currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
        // Read as NSText, whose selectedRange is a property in Darling's headers too.
        let fromEnd = currentEditor().map { $0.string.utf16.count - $0.selectedRange.location - $0.selectedRange.length }
        stringValue = value
        guard let fromEnd, let editor = currentEditor() else { return }
        editor.selectedRange = NSRange(location: max(0, value.utf16.count - fromEnd), length: 0)
    }
}

// In an extension: in the declaration it would isolate the whole class where NSView is not isolated.
extension ActivatingSearchField: ToolbarFocusKeeping {}

#if !OPENSWIFTUI_DARLING
extension AppKitSearchField.Coordinator: NSSearchFieldDelegate {}
#endif
#endif

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Marks this view as searchable, with a search field in the window's toolbar.
    ///
    /// - Parameters:
    ///   - text: The text to display and edit in the search field.
    ///   - placement: Where the search field should appear.
    ///   - prompt: The key of the text that the empty field shows.
    nonisolated public func searchable(
        text: Binding<String>,
        placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey
    ) -> some View {
        modifier(SearchableTextModifier(text: text, placement: placement, prompt: Text(prompt)))
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Associates a completion string with a search suggestion view.
    nonisolated public func searchCompletion(_ completion: String) -> some View {
        _trait(SearchCompletionTraitKey.self, completion)
    }
}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Configures search suggestions for a searchable view.
    nonisolated public func searchSuggestions<S: View>(
        @ViewBuilder _ suggestions: () -> S
    ) -> some View {
        modifier(SearchSuggestionsModifier(suggestions: suggestions()))
    }
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Marks this view as searchable with editable tokens and programmatic presentation.
    nonisolated public func searchable<C, T>(
        text: Binding<String>,
        editableTokens: Binding<C>,
        isPresented: Binding<Bool>,
        placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View
    where C: RandomAccessCollection, C: RangeReplaceableCollection, T: View, C.Element: Identifiable {
        modifier(
            SearchableEditableTokensModifier(
                text: text,
                editableTokens: editableTokens,
                isPresented: isPresented,
                placement: placement,
                prompt: prompt,
                token: token
            )
        )
    }
}
