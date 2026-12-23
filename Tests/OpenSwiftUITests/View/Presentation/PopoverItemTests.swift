// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import Testing

private struct Item: Identifiable {
    var id: Int
}

private final class Shown {
    var views: [Int: NSView] = [:]
}

private struct Marker: NSViewRepresentable {
    let id: Int
    let shown: Shown

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        shown.views[id] = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}

@MainActor
@Suite(.serialized)
struct PopoverItemTests {
    @Test
    func thePopoverFollowsTheItem() async throws {
        let shown = Shown()
        func content(_ item: Item?) -> some View {
            Color.red.popover(item: .constant(item), arrowEdge: .bottom) { item in
                Marker(id: item.id, shown: shown).frame(width: 40, height: 30)
            }
        }
        let frame = CGRect(x: 0, y: 0, width: 200, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content(nil))
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        window.orderFront(nil)
        defer { window.close() }

        func show(_ item: Item?, until condition: () -> Bool) async throws {
            host.rootView = content(item)
            for _ in 0 ..< 60 where !condition() {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(nanoseconds: 50_000_000)
            }
        }

        try await show(Item(id: 1)) { shown.views[1]?.window != nil }
        let popover = try #require(shown.views[1]?.window)
        #expect(popover !== window && popover.isVisible)
        try await show(Item(id: 2)) { shown.views[2]?.window != nil }
        #expect(shown.views[2]?.window != nil)
        #expect(shown.views[1]?.window == nil)
        // A closed popover keeps its content in a hidden window.
        try await show(nil) { !popover.isVisible }
        #expect(!popover.isVisible)
    }

    @Test
    func dismissingRemovesTheItem() {
        var item: Item? = Item(id: 1)
        let isPresent = Binding(get: { item }, set: { item = $0 }).isPresent()
        #expect(isPresent.wrappedValue)
        isPresent.wrappedValue = true
        #expect(item?.id == 1)
        isPresent.wrappedValue = false
        #expect(item == nil && !isPresent.wrappedValue)
    }
}
#endif
