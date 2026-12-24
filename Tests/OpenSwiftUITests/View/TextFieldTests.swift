//
//  TextFieldTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Foundation
import OpenSwiftUI
import Testing

@MainActor
private func fields(in view: NSView) -> [NSTextField] {
    ((view as? NSTextField).map { $0.isEditable ? [$0] : [] } ?? []) + view.subviews.flatMap { fields(in: $0) }
}

@MainActor
private func settle(_ host: NSView) async throws {
    for _ in 0 ..< 5 {
        try await Task.sleep(nanoseconds: 20_000_000)
        host.needsLayout = true
        host.layoutSubtreeIfNeeded()
    }
}

@MainActor
private func withField(
    _ content: some View,
    check: (NSWindow, NSHostingView<AnyView>, NSTextField) async throws -> Void
) async throws {
    let frame = CGRect(x: 0, y: 0, width: 300, height: 100)
    let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: AnyView(content))
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    try await settle(host)
    let field = try #require(fields(in: host).first)
    try await check(window, host, field)
}

@MainActor
private final class Record {
    var value = 1.23456
    var writes = 0

    @available(macOS 12.0, *)
    func field() -> TextField<Text> {
        TextField(
            "Size",
            value: Binding(get: { self.value }, set: { self.value = $0; self.writes += 1 }),
            format: .number.precision(.fractionLength(0 ... 2)).locale(Locale(identifier: "en_US"))
        )
    }
}

@MainActor
private final class Store<Value> {
    var value: Value
    var writes = 0

    init(_ value: Value) {
        self.value = value
    }

    var binding: Binding<Value> {
        Binding(get: { self.value }, set: { self.value = $0; self.writes += 1 })
    }
}

private func decimalFormatter() -> NumberFormatter {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.locale = Locale(identifier: "en_US")
    return formatter
}

/// Focuses the field and replaces its whole text the way typing does.
@MainActor
private func enter(_ text: String, into field: NSTextField, of window: NSWindow) throws {
    try #require(window.makeFirstResponder(field))
    let editor = try #require(field.currentEditor() as? NSTextView)
    editor.insertText(text, replacementRange: NSRange(location: 0, length: (editor.string as NSString).length))
}

@MainActor
@Suite(.serialized)
struct TextFieldTests {
    // Mutation: ignore the style, or leave a plain field's bezel or background on.
    @Test
    func stylesSetTheBorderOfTheField() async throws {
        let field = TextField("Name", text: .constant(""))
        try await withField(field.textFieldStyle(RoundedBorderTextFieldStyle())) { _, host, native in
            #expect(native.isBezeled)
            #expect(native.bezelStyle == .roundedBezel)

            host.rootView = AnyView(field.textFieldStyle(PlainTextFieldStyle()))
            try await settle(host)
            let plain = try #require(fields(in: host).first)
            #expect(plain === native)
            #expect(!plain.isBezeled)
            #expect(!plain.drawsBackground)

            host.rootView = AnyView(field.textFieldStyle(SquareBorderTextFieldStyle()))
            try await settle(host)
            let square = try #require(fields(in: host).first)
            #expect(square === native)
            #expect(square.isBezeled)
            #expect(square.drawsBackground)
            #expect(square.bezelStyle == .squareBezel)
        }
    }

    // Mutation: drop the prompt.
    @Test
    func aStringTitleTakesAPrompt() async throws {
        let title = "Name"
        let field = TextField(title, text: .constant(""), prompt: Text("Required"))
        try await withField(field) { _, _, native in
            #expect(native.placeholderString == "Required")
        }
    }

    // Mutation: compare the draft with the value instead of the text shown, or always parse it.
    @Test
    @available(macOS 12.0, *)
    func focusAndReturnWithoutAnEditWriteNothing() async throws {
        let record = Record()
        try await withField(record.field()) { window, host, field in
            #expect(field.stringValue == "1.23")
            try #require(window.makeFirstResponder(field))
            window.makeFirstResponder(nil)
            field.sendAction(field.action, to: field.target)
            try await settle(host)
            #expect(record.writes == 0)
            #expect(record.value == 1.23456)
        }
    }

    // Mutation: write on every change, or keep the old text as the baseline after a commit.
    @Test
    @available(macOS 12.0, *)
    func returnThenBlurWritesOnce() async throws {
        let record = Record()
        try await withField(record.field()) { window, host, field in
            try enter("12", into: field, of: window)
            #expect(record.writes == 0)
            field.sendAction(field.action, to: field.target)
            window.makeFirstResponder(nil)
            try await settle(host)
            #expect(record.writes == 1)
            #expect(record.value == 12)
            #expect(field.stringValue == "12")
        }
    }

    // Mutation: leave the unparsable draft in the field, or write for it.
    @Test
    @available(macOS 12.0, *)
    func anUnparsableDraftRestoresTheValue() async throws {
        let record = Record()
        try await withField(record.field()) { window, host, field in
            try enter("x", into: field, of: window)
            window.makeFirstResponder(nil)
            try await settle(host)
            #expect(record.writes == 0)
            #expect(field.stringValue == "1.23")
        }
    }

    // Mutation: no commit on dismantle, or a commit of an unchanged text.
    @Test(arguments: [("12", 1), ("1.23", 0)])
    @available(macOS 12.0, *)
    func removingAFieldInUseCommitsOnlyAChangedDraft(draft: String, writes: Int) async throws {
        let record = Record()
        try await withField(record.field()) { window, host, field in
            try enter(draft, into: field, of: window)
            host.rootView = AnyView(EmptyView())
            try await settle(host)
            #expect(record.writes == writes)
        }
    }

    // Mutation: never reformat a formatted field after its first value.
    @Test
    @available(macOS 12.0, *)
    func anOutsideChangeIsShown() async throws {
        let record = Record()
        try await withField(record.field()) { _, host, field in
            record.value = 5
            host.rootView = AnyView(record.field())
            try await settle(host)
            #expect(field.stringValue == "5")
        }
    }

    // Mutation: write on every change, or drop either callback.
    @Test
    func aFormatterFieldWritesOnReturnAndReportsEditing() async throws {
        let store = Store(3)
        var editing: [Bool] = []
        var commits = 0
        let field = TextField(
            "Count",
            value: store.binding,
            formatter: decimalFormatter(),
            onEditingChanged: { editing.append($0) },
            onCommit: { commits += 1 }
        )
        try await withField(field) { window, host, native in
            #expect(native.stringValue == "3")
            try enter("12", into: native, of: window)
            #expect(store.writes == 0)
            native.sendAction(native.action, to: native.target)
            window.makeFirstResponder(nil)
            try await settle(host)
            #expect(store.writes == 1)
            #expect(store.value == 12)
            #expect(commits == 1)
            #expect(editing == [true, false])
        }
    }

    // Mutation: write whatever parses (1.5 truncated to Int), or keep the rejected draft.
    @Test(arguments: ["x", "1.5"])
    func aDraftThatIsNotTheValueTypeIsDropped(draft: String) async throws {
        let store = Store(3)
        let field = TextField("Count", value: store.binding, formatter: decimalFormatter())
        try await withField(field) { window, host, native in
            try enter(draft, into: native, of: window)
            window.makeFirstResponder(nil)
            try await settle(host)
            #expect(store.writes == 0)
            #expect(native.stringValue == "3")
        }
    }

    // Mutation: cast the parsed object to the wrapped type only, or show "nil".
    @Test
    func anOptionalValueStartsEmptyAndTakesANumber() async throws {
        let store = Store(Int?.none)
        let title = "Count"
        let field = TextField(title, value: store.binding, formatter: decimalFormatter(), prompt: Text("Required"))
        try await withField(field) { window, host, native in
            #expect(native.stringValue == "")
            #expect(native.placeholderString == "Required")
            try enter("7", into: native, of: window)
            window.makeFirstResponder(nil)
            try await settle(host)
            #expect(store.value == 7)
        }
    }

    // Mutation: describe the value when the formatter returns no string.
    @Test
    func aValueTheFormatterCannotShowLeavesTheFieldEmpty() async throws {
        let field = TextField(value: .constant("abc"), formatter: decimalFormatter()) { Text("Count") }
        try await withField(field) { _, _, native in
            #expect(native.stringValue == "")
        }
    }
}
#endif
