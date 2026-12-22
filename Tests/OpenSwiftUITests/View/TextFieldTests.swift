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
            #expect(!plain.isBezeled)
            #expect(!plain.drawsBackground)

            host.rootView = AnyView(field.textFieldStyle(SquareBorderTextFieldStyle()))
            try await settle(host)
            let square = try #require(fields(in: host).first)
            #expect(square.isBezeled)
            #expect(square.drawsBackground)
            #expect(square.bezelStyle == .squareBezel)
        }
    }
}
#endif
