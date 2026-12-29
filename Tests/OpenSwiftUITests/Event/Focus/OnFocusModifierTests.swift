//
//  OnFocusModifierTests.swift
//  OpenSwiftUITests

@_spi(Private) @testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

#if os(macOS)
import AppKit

@MainActor
private final class FocusRecord {
    var reported: [Bool] = []
    var bound = false
    var bind: (Bool) -> Void = { _ in }
}

/// Where `onFocus` is, next to the app's own `focused`.
private enum Placement: CaseIterable {
    case inside
    case outside
}

private struct BoundField: View {
    let record: FocusRecord
    let placement: Placement
    @FocusState private var focused: Bool

    private var field: some View {
        TextField("first", text: .constant(""), prompt: Text("first"))
    }

    var body: some View {
        let _ = (record.bound = focused)
        VStack {
            switch placement {
            case .inside: field.onFocus { record.reported.append($0) }.focused($focused)
            case .outside: field.focused($focused).onFocus { record.reported.append($0) }
            }
        }
        .onAppear { record.bind = { focused = $0 } }
    }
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
private func fields(in view: NSView) -> [NSTextField] {
    let own = (view as? NSTextField).map { $0.isEditable ? [$0] : [] } ?? []
    return own + view.subviews.flatMap { fields(in: $0) }
}

/// Shows `content` in a window with nothing focused and hands over its fields.
@MainActor
private func withFields(
    _ content: some View,
    record: FocusRecord,
    check: (NSWindow, NSView, [String: NSTextField]) async throws -> Void
) async throws {
    _ = NSApplication.shared
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
        styleMask: [.titled], backing: .buffered, defer: false
    )
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content)
    window.contentView = host
    window.makeKeyAndOrderFront(nil)
    defer { window.close() }
    try await settle(host)
    window.makeFirstResponder(nil)
    try await settle(host)
    record.reported = []
    let named = fields(in: host).map { ($0.placeholderString ?? "", $0) }
    try await check(window, host, Dictionary(uniqueKeysWithValues: named))
}
#endif

@MainActor
@Suite(.serialized, .tags(.aigc))
struct OnFocusModifierTests {
    @Test
    func listHasStackBehaviorKeepsTheView() {
        #expect(type(of: Text("a").listHasStackBehavior()) == Text.self)
    }

    #if os(macOS)
    @Test
    func onFocusReportsGettingAndLosingTheFocus() async throws {
        let record = FocusRecord()
        let content = VStack {
            TextField("first", text: .constant(""), prompt: Text("first")).onFocus { record.reported.append($0) }
            TextField("second", text: .constant(""), prompt: Text("second"))
        }
        try await withFields(content, record: record) { window, host, fields in
            window.makeFirstResponder(try #require(fields["first"]))
            try await settle(host)
            #expect(record.reported == [true])
            window.makeFirstResponder(try #require(fields["second"]))
            try await settle(host)
            #expect(record.reported == [true, false])
        }
    }

    @Test(arguments: Placement.allCases)
    fileprivate func theFocusBindingOfTheAppStillWorks(placement: Placement) async throws {
        let record = FocusRecord()
        try await withFields(BoundField(record: record, placement: placement), record: record) { window, host, fields in
            let field = try #require(fields["first"])
            record.bind(true)
            try await settle(host)
            #expect(field.currentEditor() != nil)
            #expect(record.reported == [true])
            window.makeFirstResponder(nil)
            try await settle(host)
            #expect(!record.bound)
            #expect(record.reported == [true, false])
        }
    }

    @Test
    func onFocusOnTwoFieldsDoesNotMoveTheFocus() async throws {
        let record = FocusRecord()
        let content = VStack {
            TextField("first", text: .constant(""), prompt: Text("first"))
            TextField("second", text: .constant(""), prompt: Text("second"))
        }
        .onFocus { record.reported.append($0) }
        try await withFields(content, record: record) { window, host, fields in
            let first = try #require(fields["first"])
            let second = try #require(fields["second"])
            #expect(first.currentEditor() == nil && second.currentEditor() == nil)
            window.makeFirstResponder(second)
            try await settle(host)
            #expect(second.currentEditor() != nil)
            #expect(record.reported == [true])
            window.makeFirstResponder(first)
            try await settle(host)
            #expect(first.currentEditor() != nil)
            #expect(record.reported.last == true)
        }
    }
    #endif
}
