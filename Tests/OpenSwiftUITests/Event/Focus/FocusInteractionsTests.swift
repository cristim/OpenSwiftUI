//
//  FocusInteractionsTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Foundation
@testable import OpenSwiftUI
import Testing

// Focus is reported, and the graph updated, on later turns of the main queue.
@MainActor
private func settle(_ host: NSView) async throws {
    for _ in 0 ..< 5 {
        try await Task.sleep(nanoseconds: 50_000_000)
        host.needsLayout = true
        host.layoutSubtreeIfNeeded()
    }
}

/// The responder views of `focusable`, whether or not they accept focus now.
@MainActor
private func responders(in view: NSView) -> [NSView] {
    let own = String(describing: type(of: view)).hasSuffix("ResponderView") ? [view] : []
    return own + view.subviews.flatMap { responders(in: $0) }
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
    // Outermost first: the larger view contains the smaller one.
    let targets = responders(in: host).sorted { $0.bounds.width > $1.bounds.width }
    try #require(!targets.isEmpty)
    try await check(window, host, targets)
}

@MainActor
private final class Record {
    var values: [String: Bool] = [:]
    var focus: (() -> Void)?
}

private struct Probe: View {
    let name: String
    let record: Record
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        let _ = (record.values[name] = isFocused)
        Color.red
    }
}

private struct RequestedFocus: View {
    let record: Record
    @FocusState private var focused: Bool

    var body: some View {
        Color.red.focusable(interactions: [])
            .focused($focused)
            .onAppear { record.focus = { focused = true } }
    }
}

@MainActor
@Suite(.serialized)
struct FocusInteractionsTests {
    // Mutations: read the access setting when the view updates; drop `activate`'s
    // access condition; accept the empty set.
    @Test(arguments: [
        (FocusInteractions.automatic, true, true),
        (FocusInteractions.edit, true, true),
        (FocusInteractions.activate, false, true),
        (FocusInteractions(rawValue: 1 << 2), true, true),
        (FocusInteractions(), false, false),
    ])
    func keyboardAccessIsAskedWhenNeeded(
        interactions: FocusInteractions, withoutAccess: Bool, withAccess: Bool
    ) async throws {
        let saved = FullKeyboardAccess.isEnabled
        defer { FullKeyboardAccess.isEnabled = saved }
        try await withHost(Color.red.focusable(interactions: interactions)) { _, _, targets in
            // No suspension below, so no other test sees the replaced setting.
            for (access, expected) in [(false, withoutAccess), (true, withAccess), (false, withoutAccess)] {
                FullKeyboardAccess.isEnabled = { access }
                #expect(targets[0].acceptsFirstResponder == expected)
                #expect(targets[0].canBecomeKeyView == expected)
            }
        }
    }

    // Mutation: drop `takesRequestedFocusOnly`.
    @Test
    func emptySetTakesRequestedFocus() async throws {
        let record = Record()
        try await withHost(RequestedFocus(record: record)) { window, host, targets in
            #expect(window.firstResponder !== targets[0])
            try #require(record.focus)()
            try await settle(host)
            #expect(window.firstResponder === targets[0])
        }
    }

    // Mutation: do not give the responder view this view's observer.
    @Test
    func contentSeesFocusComeAndGo() async throws {
        let record = Record()
        try await withHost(Probe(name: "child", record: record).focusable()) { window, host, targets in
            #expect(record.values["child"] == false)
            #expect(window.makeFirstResponder(targets[0]))
            try await settle(host)
            #expect(record.values["child"] == true)
            #expect(window.makeFirstResponder(nil))
            try await settle(host)
            #expect(record.values["child"] == false)
        }
    }

    // Mutation: leave `isFocused` of the outer view in place for the inner content.
    @Test
    func innerViewDoesNotInheritOuterFocus() async throws {
        let record = Record()
        let content = VStack {
            Probe(name: "inner", record: record).frame(width: 40, height: 40).focusable()
            Probe(name: "outer", record: record)
        }
        .frame(width: 120, height: 120)
        .focusable()
        try await withHost(content) { window, host, targets in
            try #require(targets.count == 2)
            #expect(window.makeFirstResponder(targets[0]))
            try await settle(host)
            #expect(record.values == ["outer": true, "inner": false])
        }
    }
}
#endif
