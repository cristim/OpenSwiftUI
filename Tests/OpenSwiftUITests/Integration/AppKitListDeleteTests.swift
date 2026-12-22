#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly) @testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

private final class Model {
    var selection: Set<Int> = []
    var deleted: [[Int]] = []
    var commands = 0
    var items = [0, 1, 2, 3, 4]
    var binding: Binding<Set<Int>> { Binding(get: { self.selection }, set: { self.selection = $0 }) }
}

/// Takes the keys that the list passes on.
private final class KeyRecorder: NSView {
    var keys = 0
    override func keyDown(with event: NSEvent) { keys += 1 }
}

private func keyView(in parent: NSView) -> ListKeyView? {
    parent as? ListKeyView ?? parent.subviews.lazy.compactMap { keyView(in: $0) }.first
}

@MainActor
private func makeList<Content: View>(_ content: Content) -> (NSWindow, KeyRecorder) {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 140, height: 200)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let recorder = KeyRecorder(frame: frame)
    let host = NSHostingView(rootView: content.frame(width: frame.width, height: frame.height))
    host.frame = frame
    recorder.addSubview(host)
    window.contentView = recorder
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    host.layoutSubtreeIfNeeded()
    return (window, recorder)
}

@MainActor
private func withList<Content: View>(_ content: Content, check: (NSWindow, KeyRecorder) throws -> Void) throws {
    let (window, recorder) = makeList(content)
    defer { window.close() }
    #expect(window.makeFirstResponder(try #require(keyView(in: recorder))))
    try check(window, recorder)
}

@MainActor
private func press(_ characters: String, _ modifiers: NSEvent.ModifierFlags = [], in window: NSWindow) throws {
    window.firstResponder?.keyDown(with: try #require(NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
        windowNumber: window.windowNumber, context: nil, characters: characters,
        charactersIgnoringModifiers: characters, isARepeat: false, keyCode: 0
    )))
}

private let (deleteKey, upArrow, downArrow) = ("\u{7f}", "\u{f700}", "\u{f701}")

@MainActor
private func rows(_ ids: Range<Int>, of model: Model, disabled: Int? = nil) -> some View {
    ForEach(ids, id: \.self) { id in
        Color.clear.frame(height: 30).deleteDisabled(id == disabled)
    }
    .onDelete { model.deleted.append($0.map { $0 }) }
}

@Test(.tags(.aigc))
@MainActor
func deleteKeyDeletesTheSelectedRowsOfOneForEach() throws {
    let model = Model()
    // 9 is a row that is gone, 2 cannot be deleted.
    model.selection = [1, 2, 3, 9, 10, 12]
    let list = List(selection: model.binding) {
        rows(0..<4, of: model, disabled: 2)
        rows(10..<13, of: model)
    }
    try withList(list) { window, recorder in
        try press(deleteKey, in: window)
        #expect(model.deleted == [[1, 3]])
        #expect(model.selection.isEmpty)
        model.selection = [10, 12]
        try press(deleteKey, in: window)
        #expect(model.deleted == [[1, 3], [0, 2]] && recorder.keys == 0)
        // With only a row that cannot be deleted, the key is passed on and the selection stays.
        model.selection = [2]
        try press(deleteKey, in: window)
        #expect(model.deleted.count == 2 && recorder.keys == 1 && model.selection == [2])
    }
}

@Test(.tags(.aigc))
@MainActor
func deleteCommandReplacesTheRowActions() throws {
    let model = Model()
    model.selection = [1]
    let list = List(selection: model.binding) { rows(0..<3, of: model) }
        .onDeleteCommand { model.commands += 1 }
        .onExitCommand { model.commands += 10 }
    try withList(list) { window, _ in
        try press(deleteKey, in: window)
        #expect(model.commands == 1 && model.deleted.isEmpty && model.selection == [1])
        try press("\u{1b}", in: window)
        #expect(model.commands == 11)
        // As the Edit menu's Delete does.
        _ = window.firstResponder?.tryToPerform(NSSelectorFromString("delete:"), with: nil)
        #expect(model.commands == 12)
    }
}

/// Rows from state, so that a deletion changes their offsets.
private struct StateRows: View {
    let model: Model
    @State private var items = [0, 1, 2, 3]

    var body: some View {
        List(selection: model.binding) {
            ForEach(items, id: \.self) { _ in Color.clear.frame(height: 30) }
                .onDelete { offsets in
                    model.deleted.append(offsets.map { $0 })
                    for offset in offsets.reversed() { items.remove(at: offset) }
                }
        }
    }
}

@Test(.tags(.aigc))
@MainActor
func aSecondDeleteBeforeTheRunLoopSeesTheNewOffsets() throws {
    let model = Model()
    model.selection = [1]
    try withList(StateRows(model: model)) { window, _ in
        try press(deleteKey, in: window)
        model.selection = [2]
        try press(deleteKey, in: window)
        #expect(model.deleted == [[1], [1]])
    }
}

/// Two ForEach over one array, split by position. Their IDs are the elements or the indices.
private struct SharedRows: View {
    let model: Model
    let positional: Bool
    @State private var items = [0, 1, 2, 3, 4]

    var body: some View {
        let ids = positional ? Array(items.indices) : items
        List(selection: model.binding) {
            ForEach(ids.prefix(2), id: \.self) { _ in Color.clear.frame(height: 30) }
                .onDelete { remove($0, from: 0) }
            ForEach(ids.dropFirst(2), id: \.self) { _ in Color.clear.frame(height: 30) }
                .onDelete { remove($0, from: 2) }
        }
    }

    private func remove(_ offsets: IndexSet, from start: Int) {
        for offset in offsets.reversed() { items.remove(at: start + offset) }
        model.items = items
    }
}

// In an update, enqueued actions wait for its end.
@Test(.tags(.aigc), arguments: [false, true], [false, true])
@MainActor
func twoForEachOverOneArrayDeleteOnlyTheFirstOnesRows(positional: Bool, inUpdate: Bool) throws {
    let model = Model()
    model.selection = [0, 3]
    try withList(SharedRows(model: model, positional: positional)) { window, recorder in
        let pressAndCheck = {
            try press(deleteKey, in: window)
            #expect(model.items == [1, 2, 3, 4])
            #expect(model.selection.isEmpty)
        }
        if inUpdate {
            try Update.perform { try pressAndCheck() }
        } else {
            try pressAndCheck()
        }
        try press(deleteKey, in: window)
        #expect(model.items == [1, 2, 3, 4] && recorder.keys == 1)
    }
}

// Also when the row with that value in one of them cannot be deleted.
@Test(.tags(.aigc), arguments: [nil, 1] as [Int?])
@MainActor
func aValueInTwoForEachDeletesNothing(disabled: Int?) throws {
    let model = Model()
    model.selection = [1]
    let list = List(selection: model.binding) {
        rows(0..<3, of: model, disabled: disabled)
        rows(0..<3, of: model)
    }
    try withList(list) { window, recorder in
        try press(deleteKey, in: window)
        #expect(model.deleted.isEmpty && model.selection == [1] && recorder.keys == 1)
    }
}

@Test(.tags(.aigc))
@MainActor
func arrowsMoveAndExtendTheSelection() throws {
    let model = Model()
    let list = List(selection: model.binding) { rows(0..<4, of: model) }
    try withList(list) { window, _ in
        let steps: [(String, NSEvent.ModifierFlags, Set<Int>)] = [
            (downArrow, [], [0]), (downArrow, [], [1]), (downArrow, .shift, [1, 2]),
            (downArrow, .shift, [1, 2, 3]), (upArrow, .shift, [1, 2]), (upArrow, [], [1]),
        ]
        for (key, modifiers, selection) in steps {
            try press(key, modifiers, in: window)
            #expect(model.selection == selection)
        }
    }
}

@Test(.tags(.aigc), arguments: ["\r", "\u{3}"])
@MainActor
@available(macOS 13.0, *)
func returnRunsThePrimaryActionWithTheSelection(key: String) throws {
    let model = Model()
    var runs: [Set<Int>] = []
    let list = List(selection: model.binding) { rows(0..<3, of: model) }
        .contextMenu(forSelectionType: Int.self) { _ in EmptyView() } primaryAction: { runs.append($0) }
    try withList(list) { window, recorder in
        try press(key, in: window)
        #expect(runs.isEmpty && recorder.keys == 1)
        model.selection = [0, 2]
        try press(key, in: window)
        #expect(runs == [[0, 2]] && recorder.keys == 1)
        try press(deleteKey, in: window)
        #expect(model.deleted == [[0, 2]] && runs.count == 1)
    }
}

@Test(.tags(.aigc), arguments: [false, true])
@MainActor
@available(macOS 13.0, *)
func aPrimaryActionAloneTakesKeyFocusUnlessDisabled(disabled: Bool) throws {
    let model = Model()
    model.selection = [1]
    var runs: [Set<Int>] = []
    let list = List(selection: model.binding) {
        ForEach(0..<3, id: \.self) { _ in Color.clear.frame(height: 30) }
    }
    .contextMenu(forSelectionType: Int.self) { _ in EmptyView() } primaryAction: { runs.append($0) }
    .disabled(disabled)
    let (window, recorder) = makeList(list)
    defer { window.close() }
    let responder = try #require(keyView(in: recorder))
    #if OPENSWIFTUI_DARLING
    #expect(responder.acceptsFirstResponder() != disabled)
    #else
    #expect(responder.acceptsFirstResponder != disabled)
    #endif
    // Sent to the view itself: a disabled list never gets the focus.
    responder.keyDown(with: try #require(NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
        windowNumber: window.windowNumber, context: nil, characters: "\r",
        charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 0
    )))
    #expect(runs == (disabled ? [] : [[1]]))
    #expect(recorder.keys == (disabled ? 1 : 0))
}

@Test(.tags(.aigc))
@MainActor
func aClickInTheFocusedListDoesNotTakeTheFocusBack() async throws {
    let (window, recorder) = makeList(Color.clear)
    defer { window.close() }
    let (list, field) = (ListKeyView(), ListKeyView())
    for view in [list, field] {
        view.configure(delete: { true }, move: nil, activate: nil, exit: nil)
        recorder.addSubview(view)
    }
    let state = ListKeyboardState<Int>()
    state.responder = list
    #expect(window.makeFirstResponder(list))
    state.click(1)
    #expect(window.makeFirstResponder(field))
    try await Task.sleep(nanoseconds: 100_000_000)
    #expect(window.firstResponder === field)
}

@Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
@MainActor
func rowClickGivesTheListKeyboardFocus() async throws {
    let model = Model()
    // Not one v6 block around the test: the forced version is global, and the wait suspends.
    let (window, recorder) = Semantics.v6.test {
        makeList(List(selection: model.binding) { rows(0..<4, of: model) })
    }
    defer { window.close() }
    let responder = try #require(keyView(in: recorder))
    try Semantics.v6.test {
        let hosted = try #require(sequence(first: responder, next: \.superview)
            .first { !$0.gestureRecognizers.isEmpty })
        let recognizer = try #require(hosted.gestureRecognizers.first as? AppKitGestureRecognizer)
        let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].map { type in
            try #require(NSEvent.mouseEvent(
                with: type, location: hosted.convert(CGPoint(x: 70, y: 45), to: nil), modifierFlags: [],
                timestamp: 1, windowNumber: window.windowNumber, context: nil, eventNumber: 1,
                clickCount: 1, pressure: 1
            ))
        }
        Update.perform {
            recognizer.mouseDown(with: events[0])
            recognizer.mouseUp(with: events[1])
        }
    }
    // The click takes the focus from the main queue.
    let end = Date().addingTimeInterval(3)
    while window.firstResponder !== responder && Date() < end {
        try await Task.sleep(nanoseconds: 20_000_000)
    }
    #expect(window.firstResponder === responder)
    #expect(model.selection == [1])
    try Semantics.v6.test { try press(downArrow, in: window) }
    #expect(model.selection == [2])
}
#endif
