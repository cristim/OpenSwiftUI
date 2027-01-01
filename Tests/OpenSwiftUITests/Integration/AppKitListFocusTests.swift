//
//  AppKitListFocusTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

private func keyView(in parent: NSView) -> ListKeyView? {
    parent as? ListKeyView ?? parent.subviews.lazy.compactMap { keyView(in: $0) }.first
}

private func textField(in parent: NSView) -> NSTextField? {
    if let field = parent as? NSTextField, field.isEditable { return field }
    return parent.subviews.lazy.compactMap { textField(in: $0) }.first
}

@MainActor
private final class Probe {
    var isFocused: () -> Bool = { false }
    var setFocus: (Bool) -> Void = { _ in }
    var target: () -> Target? = { nil }
    var commands = 0
}

private let command = NSSelectorFromString("listFocusTestCommand:")

private enum Target: Hashable {
    case list, row
}

/// A list and a field in one of its rows that share a `FocusState`.
private struct SharedFocusList: View {
    let probe: Probe
    @FocusState private var focus: Target?
    @State private var selection: Int?

    var body: some View {
        List(selection: $selection) {
            ForEach(0 ..< 1, id: \.self) { _ in
                TextField("", text: .constant("text")).focused($focus, equals: .row)
            }
        }
        .focused($focus, equals: .list)
        .onAppear { probe.target = { focus } }
    }
}

/// A list that is longer than its frame, with a field below it.
private struct LongListAndField: View {
    let probe: Probe
    @FocusState private var focus: Bool
    @State private var selection: Int?

    var body: some View {
        VStack {
            List(selection: $selection) {
                ForEach(0 ..< 30, id: \.self) { _ in Color.clear.frame(height: 22) }
            }
            .focused($focus)
            .frame(height: 100)
            TextField("", text: .constant("below"))
                // Narrower than the rows, which are inset.
                .frame(width: 100)
        }
        .onAppear { probe.setFocus = { focus = $0 } }
    }
}

private struct FocusedList: View {
    let probe: Probe
    let hasField: Bool
    @FocusState private var focus: Bool
    @State private var selection: Int?

    var body: some View {
        List(selection: $selection) {
            ForEach(0 ..< 3, id: \.self) { id in
                if hasField, id == 0 {
                    TextField("", text: .constant("text"))
                } else {
                    Color.clear.frame(height: 22)
                }
            }
        }
        .focused($focus)
        .onCommand(command) { probe.commands += 1 }
        .onAppear {
            probe.isFocused = { focus }
            probe.setFocus = { focus = $0 }
        }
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
private func withHost<Content: View>(
    _ content: (Probe) -> Content,
    check: (NSWindow, NSView, Probe) async throws -> Void
) async throws {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 200, height: 200)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let probe = Probe()
    let host = NSHostingView(rootView: content(probe))
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    try await settle(host)
    try await check(window, host, probe)
}

@MainActor
private func withFocusedList(
    hasField: Bool = false,
    check: (NSWindow, NSView, Probe) async throws -> Void
) async throws {
    try await withHost({ FocusedList(probe: $0, hasField: hasField) }, check: check)
}

/// A focus target and one inside it, bound to two values of one state, without a view graph:
/// the test chooses which of the two updates first.
@MainActor
private final class NestedTargets {
    private final class Location {}

    let window = NSWindow(
        contentRect: CGRect(x: 0, y: 0, width: 100, height: 100),
        styleMask: [.borderless], backing: .buffered, defer: false
    )
    let outer = NSView()
    let inner = NSView()
    var value = 2
    private let location = Location()
    private lazy var outerBinding = AppKitFocusBinding(view: outer) { [weak self] in
        self.map { $0.window.firstResponder === $0.inner } ?? false
    }
    private lazy var innerBinding = AppKitFocusBinding(view: inner)

    init() {
        _ = NSApplication.shared
        window.isReleasedWhenClosed = false
        outer.addSubview(inner)
        window.contentView?.addSubview(outer)
        outerBinding.takesRequestedFocusOnly = true
        innerBinding.takesRequestedFocusOnly = true
    }

    private func request(_ target: Int) -> FocusRequest {
        FocusRequest(
            location: ObjectIdentifier(location),
            value: AnyHashable(target),
            requested: value == target,
            matches: { [weak self] in self?.value == target },
            update: { _ in }
        )
    }

    func update(outerFirst: Bool, innerIsBound: Bool = true) {
        if outerFirst { outerBinding.configure(request(1)) }
        if innerIsBound { innerBinding.configure(request(2)) }
        if !outerFirst { outerBinding.configure(request(1)) }
    }

    func settle() async throws {
        try await Task.sleep(nanoseconds: 100_000_000)
    }
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct AppKitListFocusTests {
    @Test
    func focusBindingOfAListSetsAndReportsItsFocus() async throws {
        try await withFocusedList { window, host, probe in
            let list = try #require(keyView(in: host))
            probe.setFocus(true)
            try await settle(host)
            #expect(window.firstResponder === list)
            probe.setFocus(false)
            try await settle(host)
            #expect(window.firstResponder !== list)
            #expect(window.makeFirstResponder(list))
            try await settle(host)
            #expect(probe.isFocused())
        }
    }

    @Test
    func commandAroundAFocusedListRuns() async throws {
        try await withFocusedList { window, host, probe in
            #expect(window.makeFirstResponder(try #require(keyView(in: host))))
            try await settle(host)
            #expect(host.tryToPerform(command, with: nil))
            #expect(probe.commands == 1)
        }
    }

    @Test
    func viewBelowALongListIsNotInARow() async throws {
        try await withHost({ LongListAndField(probe: $0) }) { window, host, probe in
            let list = try #require(keyView(in: host))
            #expect(window.makeFirstResponder(try #require(textField(in: host))))
            try await settle(host)
            probe.setFocus(true)
            try await settle(host)
            #expect(window.firstResponder === list)
        }
    }

    @Test
    func fieldInARowKeepsItsOwnValueOfTheSharedState() async throws {
        try await withHost({ SharedFocusList(probe: $0) }) { window, host, probe in
            #expect(window.makeFirstResponder(try #require(textField(in: host))))
            try await settle(host)
            #expect(probe.target() == .row)
        }
    }

    @Test
    func movingFromTheListToAFieldInARowKeepsTheFieldFocused() async throws {
        try await withHost({ SharedFocusList(probe: $0) }) { window, host, probe in
            #expect(window.makeFirstResponder(try #require(keyView(in: host))))
            try await settle(host)
            #expect(probe.target() == .list)
            let field = try #require(textField(in: host))
            #expect(window.makeFirstResponder(field))
            try await settle(host)
            #expect(field.currentEditor() === window.firstResponder)
            #expect(probe.target() == .row)
        }
    }

    @Test(arguments: [true, false])
    func focusMovesFromAnInnerTargetToTheOuterOne(outerFirst: Bool) async throws {
        let targets = NestedTargets()
        defer { targets.window.close() }
        targets.update(outerFirst: outerFirst)
        try await targets.settle()
        try #require(targets.window.firstResponder === targets.inner)
        targets.value = 1
        targets.update(outerFirst: outerFirst)
        try await targets.settle()
        #expect(targets.window.firstResponder === targets.outer)
    }

    @Test
    func anInnerViewWithoutABindingKeepsTheFocus() async throws {
        let targets = NestedTargets()
        defer { targets.window.close() }
        #expect(targets.window.makeFirstResponder(targets.inner))
        targets.value = 1
        targets.update(outerFirst: true, innerIsBound: false)
        try await targets.settle()
        #expect(targets.window.firstResponder === targets.inner)
    }

    // Guards against rows that still claim the list's binding: the field would take the focus back.
    @Test
    func listAndAFieldInARowDoNotTakeTheFocusFromEachOther() async throws {
        try await withFocusedList(hasField: true) { window, host, probe in
            let list = try #require(keyView(in: host))
            let field = try #require(textField(in: host))
            #expect(window.makeFirstResponder(field))
            try await settle(host)
            #expect(probe.isFocused())
            #expect(field.currentEditor() === window.firstResponder)
            #expect(window.makeFirstResponder(list))
            try await settle(host)
            #expect(window.firstResponder === list)
        }
    }
}
#endif
