//
//  VariadicChildUpdateTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
struct VariadicChildUpdateTests {
    @MainActor
    private final class Record {
        var shown = ""
        var increment: () -> Void = {}
    }

    private struct Row: View {
        let name: String
        let note: String
        let record: Record
        @State private var count = 0

        var body: some View {
            record.shown = "\(name) \(note) \(count)"
            record.increment = { count += 1 }
            return Color.red
        }
    }

    // Shows the child by position, as a container that lays out its children itself does.
    private struct FirstChild: _VariadicView_UnaryViewRoot {
        func body(children: _VariadicView.Children) -> some View {
            children[0]
        }
    }

    private struct Root: View {
        let name: String
        let note: String
        let record: Record

        var body: some View {
            _VariadicView.Tree(FirstChild()) {
                // The stack keeps the row's state in the subgraph that is reused, not in the item's.
                ForEach([name], id: \.self) { item in
                    HStack { Row(name: item, note: note, record: record) }
                }
            }
        }
    }

    private func settle(_ host: NSView) async throws {
        for _ in 0 ..< 5 {
            try await Task.sleep(nanoseconds: 20_000_000)
            host.needsLayout = true
            host.layoutSubtreeIfNeeded()
        }
    }

    // Mutation, in PlaceholderInfo: compare the ids with ==, or leave the phase unset ("b 2 1").
    @Test
    func aChildKeepsItsStateUntilAnotherTakesItsPlace() async throws {
        let record = Record()
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: Root(name: "a", note: "1", record: record))
        window.contentView = host
        try await settle(host)
        record.increment()
        try await settle(host)
        #expect(record.shown == "a 1 1")

        host.rootView = Root(name: "a", note: "2", record: record)
        try await settle(host)
        #expect(record.shown == "a 2 1")

        host.rootView = Root(name: "b", note: "2", record: record)
        try await settle(host)
        #expect(record.shown == "b 2 0")
    }
}
#endif
