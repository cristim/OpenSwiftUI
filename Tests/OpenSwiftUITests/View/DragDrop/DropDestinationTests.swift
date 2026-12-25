// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import CoreTransferable
import OpenSwiftUI
import Testing
import UniformTypeIdentifiers

/// A drag over a window, with its own pasteboard.
private final class FakeDrag: NSObject, NSDraggingInfo {
    let draggingPasteboard = NSPasteboard.withUniqueName()
    var draggingLocation: NSPoint
    weak var draggingDestinationWindow: NSWindow?
    var draggingSourceOperationMask: NSDragOperation { .copy }
    var draggedImageLocation: NSPoint { draggingLocation }
    var draggedImage: NSImage? { nil }
    var draggingSource: Any? { nil }
    var draggingSequenceNumber: Int { 1 }
    var draggingFormation: NSDraggingFormation = .default
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    var springLoadingHighlight: NSSpringLoadingHighlight { .none }

    init(_ items: [(NSPasteboard.PasteboardType, Data)], at location: NSPoint) {
        draggingLocation = location
        super.init()
        draggingPasteboard.clearContents()
        draggingPasteboard.writeObjects(items.map { type, data in
            let item = NSPasteboardItem()
            item.setData(data, forType: type)
            return item
        })
    }

    func slideDraggedImage(to screenPoint: NSPoint) {}
    func resetSpringLoading() {}
    func enumerateDraggingItems(
        options: NSDraggingItemEnumerationOptions,
        for view: NSView?,
        classes: [AnyClass],
        searchOptions: [NSPasteboard.ReadingOptionKey: Any],
        using block: @escaping (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
    ) {}
}

@MainActor
@Suite(.serialized)
struct DropDestinationTests {
    private let text = NSPasteboard.PasteboardType(UTType.utf8PlainText.identifier)

    /// Hosts `content` in a window of 200 by 200 points.
    private func withHost(_ content: some View, check: (NSView) async throws -> Void) async throws {
        let frame = CGRect(x: 0, y: 0, width: 200, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content)
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        defer { window.close() }
        for _ in 0 ..< 3 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        try await check(host)
    }

    @Test
    func transferableItemsArriveInOrderWithTheirLocation() async throws {
        var dropped: [([String], CGPoint)] = []
        var targeted: [Bool] = []
        let content = Color.red.dropDestination(for: String.self) { items, location in
            dropped.append((items, location))
            return true
        } isTargeted: { targeted.append($0) }
        try await withHost(content) { host in
            let drag = FakeDrag([(text, Data("one".utf8)), (text, Data("two".utf8))], at: NSPoint(x: 30, y: 150))
            #expect(host.draggingEntered(drag) == .copy)
            #expect(targeted == [true])
            #expect(host.performDragOperation(drag))
            #expect(targeted == [true, false])
            for _ in 0 ..< 60 where dropped.isEmpty {
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            #expect(dropped.map(\.0) == [["one", "two"]])
            #expect(dropped.first?.1 == CGPoint(x: 30, y: 50))
        }
    }

    @Test
    func otherTypesAreRefused() async throws {
        var targeted: [Bool] = []
        let content = Color.red.dropDestination(for: String.self) { _, _ in true } isTargeted: { targeted.append($0) }
        try await withHost(content) { host in
            let drag = FakeDrag([(.png, Data([1]))], at: NSPoint(x: 30, y: 150))
            #expect(host.draggingEntered(drag) == [])
            #expect(!host.performDragOperation(drag))
            #expect(targeted.isEmpty)
        }
    }

    @Test
    func typeNamesWorkAsTypes() async throws {
        var targeted = false
        var dropped: [(Int, CGPoint)] = []
        let binding = Binding(get: { targeted }, set: { targeted = $0 })
        let content = Color.red.onDrop(of: ["public.utf8-plain-text"], isTargeted: binding) { providers, location in
            dropped.append((providers.count, location))
            return false
        }
        try await withHost(content) { host in
            let drag = FakeDrag([(text, Data("one".utf8))], at: NSPoint(x: 10, y: 190))
            #expect(host.draggingEntered(drag) == .copy)
            #expect(targeted)
            host.draggingExited(drag)
            #expect(!targeted)
            #expect(host.draggingEntered(drag) == .copy)
            #expect(!host.performDragOperation(drag))
            #expect(!targeted)
            #expect(dropped.map(\.0) == [1])
            #expect(dropped.first?.1 == CGPoint(x: 10, y: 10))
        }
    }

    @Test
    func aDragThatEndsWithoutInformationIsNoLongerTargeted() async throws {
        var targeted: [Bool] = []
        let content = Color.red.dropDestination(for: String.self) { _, _ in true } isTargeted: { targeted.append($0) }
        try await withHost(content) { host in
            let drag = FakeDrag([(text, Data("one".utf8))], at: NSPoint(x: 30, y: 150))
            #expect(host.draggingEntered(drag) == .copy)
            host.draggingExited(nil)
            #expect(targeted == [true, false])
        }
    }

    @Test
    func contentTypesGetTheLocation() async throws {
        var locations: [CGPoint] = []
        let content = Color.red.onDrop(of: [.utf8PlainText], isTargeted: nil) { _, location in
            locations.append(location)
            return true
        }
        try await withHost(content) { host in
            let drag = FakeDrag([(text, Data("one".utf8))], at: NSPoint(x: 10, y: 190))
            #expect(host.draggingEntered(drag) == .copy)
            #expect(host.performDragOperation(drag))
            #expect(locations == [CGPoint(x: 10, y: 10)])
        }
    }

    @Test
    func aTypeThatIsNotDeclaredMatchesByItsName() async throws {
        let name = "org.example.openswiftui.undeclared"
        let content = Color.red.onDrop(of: [name], isTargeted: nil) { $0.count == 1 }
        try await withHost(content) { host in
            let drag = FakeDrag([(NSPasteboard.PasteboardType(name), Data([1]))], at: NSPoint(x: 10, y: 10))
            #expect(host.draggingEntered(drag) == .copy)
            #expect(host.performDragOperation(drag))
        }
    }

    @Test
    func onlyOtherTypesRegisterAgain() async throws {
        var performed: [Int] = []
        func content(_ types: [UTType], _ number: Int) -> some View {
            Color.red.onDrop(of: types, isTargeted: nil) { _ in
                performed.append(number)
                return true
            }
        }
        let frame = CGRect(x: 0, y: 0, width: 200, height: 200)
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content([.utf8PlainText], 1))
        host.sizingOptions = []
        host.frame = frame
        window.contentView = host
        defer { window.close() }
        func settle() async throws {
            for _ in 0 ..< 3 {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(nanoseconds: 50_000_000)
            }
        }
        try await settle()
        #expect(host.registeredDraggedTypes.contains(text))

        // Shows whether the next update registers again.
        host.unregisterDraggedTypes()
        host.rootView = content([.utf8PlainText], 2)
        try await settle()
        #expect(host.registeredDraggedTypes.isEmpty)
        let drag = FakeDrag([(text, Data("one".utf8))], at: NSPoint(x: 10, y: 10))
        #expect(host.draggingEntered(drag) == .copy)
        #expect(host.performDragOperation(drag))
        #expect(performed == [2])

        host.rootView = content([.png], 3)
        try await settle()
        #expect(host.registeredDraggedTypes.contains(.png))
        #expect(!host.registeredDraggedTypes.contains(text))
    }
}
#endif
