//
//  AlertStringTitleTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private func descendants<T: NSView>(of type: T.Type, in view: NSView) -> [T] {
    ((view as? T).map { [$0] } ?? []) + view.subviews.flatMap { descendants(of: type, in: $0) }
}

@MainActor
struct AlertStringTitleTests {
    @Test
    func showsTitleAndMessageThenRunsTheActionAndResetsTheBinding() async throws {
        var isPresented = true
        var removals = 0
        let title = "Remove the font?"
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let host = NSHostingView(rootView: Color.clear.alert(
            title,
            isPresented: Binding(get: { isPresented }, set: { isPresented = $0 }),
            actions: { Button("Remove") { removals += 1 } },
            message: { Text("It can be added again.") }
        ))
        host.frame = frame
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }

        // The alert comes from the main queue, which runs only while this test is suspended.
        func settle(until condition: () -> Bool) async throws {
            let end = Date().addingTimeInterval(3)
            while !condition() && Date() < end {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(nanoseconds: 20_000_000)
            }
        }

        try await settle { window.attachedSheet != nil }
        let content = try #require(window.attachedSheet?.contentView)
        let texts = descendants(of: NSTextField.self, in: content).map(\.stringValue)
        #expect(texts.contains(title))
        #expect(texts.contains("It can be added again."))

        let button = try #require(descendants(of: NSButton.self, in: content).first { $0.title == "Remove" })
        button.performClick(nil)
        try await settle { !isPresented }
        #expect(removals == 1)
        #expect(!isPresented)
    }
}
#endif
