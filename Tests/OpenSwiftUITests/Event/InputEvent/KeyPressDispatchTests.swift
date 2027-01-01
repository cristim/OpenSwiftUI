//
//  KeyPressDispatchTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

/// Takes the keys that the view passes on.
private final class KeyRecorder: NSView {
    var downs = 0
    var ups = 0
    override func keyDown(with event: NSEvent) { downs += 1 }
    override func keyUp(with event: NSEvent) { ups += 1 }
}

private func keyView(in view: NSView) -> ListKeyView? {
    view as? ListKeyView ?? view.subviews.lazy.compactMap { keyView(in: $0) }.first
}

private func focusableView(in view: NSView) -> NSView? {
    #if OPENSWIFTUI_DARLING
    let accepts = view.acceptsFirstResponder()
    #else
    let accepts = view.acceptsFirstResponder
    #endif
    return accepts ? view : view.subviews.lazy.compactMap { focusableView(in: $0) }.first
}

@MainActor
private func withFocused<Content: View>(
    _ content: Content,
    check: (NSWindow, KeyRecorder) throws -> Void
) async throws {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 140, height: 200)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let recorder = KeyRecorder(frame: frame)
    let host = NSHostingView(rootView: content)
    host.frame = frame
    recorder.addSubview(host)
    window.contentView = recorder
    defer { window.close() }
    for _ in 0 ..< 3 {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(nanoseconds: 50_000_000)
    }
    // A list's scroll view accepts the focus too, and comes before its key view.
    let target: NSView? = keyView(in: host) ?? focusableView(in: host)
    #expect(window.makeFirstResponder(try #require(target)))
    try check(window, recorder)
}

@MainActor
private func send(
    _ characters: String,
    _ type: NSEvent.EventType = .keyDown,
    isARepeat: Bool = false,
    in window: NSWindow
) throws {
    let event = try #require(NSEvent.keyEvent(
        with: type, location: .zero, modifierFlags: [], timestamp: 0,
        windowNumber: window.windowNumber, context: nil, characters: characters,
        charactersIgnoringModifiers: characters, isARepeat: isARepeat, keyCode: 0
    ))
    // Darling declares the first responder as never nil, macOS as optional.
    let responder: NSResponder? = window.firstResponder
    if type == .keyUp {
        responder?.keyUp(with: event)
    } else {
        responder?.keyDown(with: event)
    }
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct KeyPressDispatchTests {
    @Test
    func innerHandlerRunsFirstAndHandledStopsThePress() async throws {
        var calls: [String] = []
        var innerResult = KeyPress.Result.ignored
        let content = Color.red.focusable()
            .onKeyPress("a") { calls.append("inner"); return innerResult }
            .onKeyPress("a") { calls.append("outer"); return .handled }
        try await withFocused(content) { window, recorder in
            try send("a", in: window)
            #expect(calls == ["inner", "outer"])
            innerResult = .handled
            try send("a", in: window)
            #expect(calls == ["inner", "outer", "inner"])
            #expect(recorder.downs == 0)
        }
    }

    @Test
    func ignoredAndUnmatchedKeysArePassedOn() async throws {
        var calls = 0
        let content = Color.red.focusable()
            .onKeyPress("a") { calls += 1; return .ignored }
        try await withFocused(content) { window, recorder in
            try send("a", in: window)
            try send("b", in: window)
            try send("a", .keyUp, in: window)
            #expect(calls == 1)
            #expect(recorder.downs == 2)
            #expect(recorder.ups == 1)
        }
    }

    @Test
    func keySetsCharactersAndPhasesSelectTheHandler() async throws {
        var calls: [String] = []
        let content = Color.red.focusable()
            .onKeyPress(keys: [.delete, .tab]) { calls.append("keys \($0.key == .delete)"); return .handled }
            .onKeyPress(characters: .decimalDigits) { calls.append("digit \($0.characters)"); return .handled }
            .onKeyPress(phases: .up) { calls.append("up \($0.characters)"); return .handled }
            .onKeyPress("r", phases: .repeat) { _ in calls.append("repeat"); return .handled }
        try await withFocused(content) { window, recorder in
            // What the Delete key and Shift-Tab send.
            try send("\u{7f}", in: window)
            try send("\u{19}", in: window)
            try send("7", in: window)
            try send("x", .keyUp, in: window)
            try send("r", in: window)
            try send("r", isARepeat: true, in: window)
            #expect(calls == ["keys true", "keys false", "digit 7", "up x", "repeat"])
            #expect(recorder.downs == 1)
        }
    }

    @Test
    func listTakesArrowKeysThatNoHandlerHandles() async throws {
        var selection: Int? = 0
        var result = KeyPress.Result.handled
        let list = List(selection: Binding(get: { selection }, set: { selection = $0 })) {
            ForEach(0 ..< 3, id: \.self) { _ in Color.clear.frame(height: 22) }
        }
        .onKeyPress(.downArrow) { result }
        try await withFocused(list) { window, _ in
            try send("\u{f701}", in: window)
            #expect(selection == 0)
            result = .ignored
            try send("\u{f701}", in: window)
            #expect(selection == 1)
        }
    }
}
#endif
