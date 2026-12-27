//
//  ResponderCommandTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private func focusTargets(in view: NSView) -> [NSView] {
    (view.acceptsFirstResponder ? [view] : []) + view.subviews.flatMap { focusTargets(in: $0) }
}

// Focus is reported, and the graph updated, on later turns of the main queue.
@MainActor
private func settle(_ host: NSView) async throws {
    for _ in 0 ..< 5 {
        try await Task.sleep(nanoseconds: 50_000_000)
        host.needsLayout = true
        host.layoutSubtreeIfNeeded()
    }
}

@MainActor
private func withHost<Content: View>(
    _ content: Content,
    check: (NSWindow, NSHostingView<Content>, [NSView]) async throws -> Void
) async throws {
    let frame = CGRect(x: 0, y: 0, width: 200, height: 200)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content)
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    try await settle(host)
    let targets = focusTargets(in: host)
    try #require(!targets.isEmpty)
    try await check(window, host, targets)
}

private final class KeyCatcher: NSView {
    var keys = 0

    override func keyDown(with event: NSEvent) {
        keys += 1
    }
}

@MainActor
private final class Retarget {
    var run: (() -> Void)?
}

private struct RetargetedView: View {
    let retarget: Retarget
    let command: Selector
    @FocusState private var focus: Int?
    @State private var id = 1

    var body: some View {
        Color.red.focusable()
            .focused($focus, equals: id)
            .onCommand(command) {}
            .onAppear {
                retarget.run = {
                    id = 2
                    focus = 2
                }
            }
    }
}

@MainActor
struct ResponderCommandTests {
    private let fire = NSSelectorFromString("responderCommandTestFire:")
    private let other = NSSelectorFromString("responderCommandTestOther:")

    @Test
    func nestedCommandsAllRunAndTheInnerOneWins() async throws {
        var inner = 0
        var outer = 0
        var others = 0
        let content = Color.red.focusable()
            .onCommand(fire) { inner += 1 }
            .onCommand(other) { others += 1 }
            .onCommand(fire) { outer += 1 }
        try await withHost(content) { window, host, targets in
            #expect(window.makeFirstResponder(targets[0]))
            try await settle(host)
            #expect(host.tryToPerform(fire, with: nil))
            #expect(host.tryToPerform(other, with: nil))
            #expect(inner == 1 && others == 1 && outer == 0)
        }
    }

    @Test
    func innerNilActionKeepsTheOuterHandlerFromRunning() async throws {
        var outer = 0
        let content = Color.red.focusable()
            .onCommand(fire, perform: nil)
            .onCommand(fire) { outer += 1 }
        try await withHost(content) { window, host, targets in
            #expect(window.makeFirstResponder(targets[0]))
            try await settle(host)
            let item = NSMenuItem(title: "Fire", action: fire, keyEquivalent: "")
            #expect(!host.validateUserInterfaceItem(item))
            _ = host.tryToPerform(fire, with: nil)
            #expect(outer == 0)
        }
    }

    @Test
    func commandsFollowTheFocus() async throws {
        let content = VStack {
            Color.red.focusable().onCommand(fire) {}
            Color.blue.focusable()
        }
        try await withHost(content) { window, host, targets in
            try #require(targets.count == 2)
            #expect(!host.responds(to: fire))
            var answers: [Bool] = []
            for target in targets {
                #expect(window.makeFirstResponder(target))
                try await settle(host)
                answers.append(host.responds(to: fire))
            }
            #expect(answers.filter { $0 }.count == 1)
        }
    }

    @Test
    func disablingTheViewRemovesTheCommand() async throws {
        func content(disabled: Bool) -> some View {
            Color.red.focusable().onCommand(fire) {}.disabled(disabled)
        }
        try await withHost(content(disabled: false)) { window, host, targets in
            #expect(window.makeFirstResponder(targets[0]))
            try await settle(host)
            #expect(host.responds(to: fire))
            host.rootView = content(disabled: true)
            try await settle(host)
            #expect(!host.responds(to: fire))
        }
    }

    @Test
    func arrowKeyRunsTheMoveCommand() async throws {
        var moves: [MoveCommandDirection] = []
        let content = Color.red.focusable().onMoveCommand { moves.append($0) }
        try await withHost(content) { window, host, targets in
            #expect(window.makeFirstResponder(targets[0]))
            try await settle(host)
            let up = String(UnicodeScalar(UInt16(NSUpArrowFunctionKey))!)
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [.numericPad, .function], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: up,
                charactersIgnoringModifiers: up, isARepeat: false, keyCode: 126
            ))
            window.sendEvent(event)
            #expect(moves == [.up])
        }
    }

    @Test
    func retargetingTheFocusedViewKeepsTheCommand() async throws {
        let retarget = Retarget()
        try await withHost(RetargetedView(retarget: retarget, command: fire)) { window, host, targets in
            #expect(window.makeFirstResponder(targets[0]))
            try await settle(host)
            #expect(host.responds(to: fire))
            let run = try #require(retarget.run)
            run()
            try await settle(host)
            #expect(host.responds(to: fire))
        }
    }

    @Test
    func inheritedActionsStayEnabled() async throws {
        try await withHost(Color.red.focusable()) { _, host, _ in
            let item = NSMenuItem(title: "Print", action: NSSelectorFromString("print:"), keyEquivalent: "")
            #expect(host.validateUserInterfaceItem(item))
        }
    }

    @Test
    func keyWithoutACommandReachesTheNextResponder() async throws {
        let content = Color.red.focusable().onCommand(fire) {}
        try await withHost(content) { window, host, _ in
            let catcher = KeyCatcher(frame: host.frame)
            window.contentView = catcher
            catcher.addSubview(host)
            try await settle(host)
            #expect(window.makeFirstResponder(try #require(focusTargets(in: host).first)))
            try await settle(host)
            #expect(host.responds(to: fire))
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: "x",
                charactersIgnoringModifiers: "x", isARepeat: false, keyCode: 7
            ))
            host.keyDown(with: event)
            #expect(catcher.keys == 1)
        }
    }

    @Test
    func focusedTextFieldCountsAsFocus() async throws {
        let content = TextField("", text: .constant("")).onCommand(fire) {}
        try await withHost(content) { window, host, targets in
            let field = try #require(targets.compactMap { $0 as? NSTextField }.first)
            #expect(!host.responds(to: fire))
            #expect(window.makeFirstResponder(field))
            try await settle(host)
            #expect(host.responds(to: fire))
        }
    }
}
#endif
