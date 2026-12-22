//
//  AlertWithoutMessageTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private func subviews<T: NSView>(of type: T.Type, in view: NSView) -> [T] {
    ((view as? T).map { [$0] } ?? []) + view.subviews.flatMap { subviews(of: type, in: $0) }
}

@MainActor
struct AlertWithoutMessageTests {
    enum Title: CaseIterable {
        case key, string, text
    }

    @Test(arguments: Title.allCases)
    func showsTheTitleThenRunsTheActionAndResetsTheBinding(kind: Title) async throws {
        var isPresented = true
        var removals = 0
        let presented = Binding(get: { isPresented }, set: { isPresented = $0 })
        let string = "Remove the font?"
        let remove = { Button("Remove") { removals += 1 } }
        let view = switch kind {
        case .key: AnyView(Color.clear.alert("Remove the font?", isPresented: presented, actions: remove))
        case .string: AnyView(Color.clear.alert(string, isPresented: presented, actions: remove))
        case .text: AnyView(Color.clear.alert(Text(verbatim: string), isPresented: presented, actions: remove))
        }
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let host = NSHostingView(rootView: view)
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
        #expect(subviews(of: NSTextField.self, in: content).map(\.stringValue).contains(string))

        let button = try #require(subviews(of: NSButton.self, in: content).first { $0.title == "Remove" })
        button.performClick(nil)
        try await settle { !isPresented }
        #expect(removals == 1)
        #expect(!isPresented)
    }
}
#endif
