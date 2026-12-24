// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Foundation
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

/// A drag source over a view in a window, with the button held and no AppKit session.
@MainActor
private final class Fixture {
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
        styleMask: [.titled],
        backing: .buffered,
        defer: false
    )
    let view = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
    let source = DragSource()
    var sessions: [[NSDraggingItem]] = []
    var isButtonDown = true
    var asked = 0

    init() {
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(view)
        source.view = view
        // A load may finish after the test that began it.
        source.isButtonDown = { [weak self] in self?.isButtonDown ?? false }
        source.beginSession = { [weak self] _, items, _, _ in
            guard let self else { return false }
            sessions.append(items)
            return true
        }
    }

    func drag(from start: CGPoint = .zero, _ provider: NSItemProvider) {
        let event = NSEvent.mouseEvent(
            with: .leftMouseDragged, location: NSPoint(x: 50, y: 50), modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        )
        source.dragged(
            from: start,
            event: event,
            data: {
                asked += 1
                return provider
            },
            preview: { _ in NSImage(size: .zero) }
        )
    }
}

private func provider(_ representations: [String: Data?]) -> NSItemProvider {
    let provider = NSItemProvider()
    for (type, data) in representations {
        provider.registerDataRepresentation(forTypeIdentifier: type, visibility: .all) { completion in
            completion(data, data == nil ? CocoaError(.fileNoSuchFile) : nil)
            return nil
        }
    }
    return provider
}

private final class HeldLoad: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: (() -> Void)?

    var finish: (() -> Void)? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return stored
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            stored = newValue
        }
    }
}

/// A provider whose load finishes when the test calls `held.finish`.
private func heldProvider(_ held: HeldLoad) -> NSItemProvider {
    let provider = NSItemProvider()
    provider.registerDataRepresentation(forTypeIdentifier: "public.png", visibility: .all) { completion in
        held.finish = { completion(Data([1]), nil) }
        return nil
    }
    return provider
}

@MainActor
private func wait(until condition: () -> Bool) async throws {
    for _ in 0 ..< 100 where !condition() {
        try await Task.sleep(nanoseconds: 20_000_000)
    }
}

/// Long enough for a load that starts nothing to have finished.
@MainActor
private func settle() async throws {
    try await Task.sleep(nanoseconds: 500_000_000)
}

@MainActor
private final class Counter {
    var count = 0
}

private final class CountingRecognizer: AppKitGestureRecognizer {
    var resets = 0

    override func reset() {
        resets += 1
        super.reset()
    }
}

/// A window that shows `content`, and the sending of mouse events at the height of its middle.
@MainActor
private final class Hosted {
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
        styleMask: [.titled],
        backing: .buffered,
        defer: false
    )

    init(_ content: NSView) {
        window.isReleasedWhenClosed = false
        window.contentView = content
        window.makeKeyAndOrderFront(nil)
        content.layoutSubtreeIfNeeded()
    }

    func send(_ type: NSEvent.EventType, x: CGFloat = 100) throws {
        let event = try #require(NSEvent.mouseEvent(
            with: type, location: NSPoint(x: x, y: 100), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1
        ))
        window.sendEvent(event)
    }
}

// Serialized: a session that ends makes every load in flight stale.
@Suite(.serialized)
@MainActor
struct DragTests {
    @Test
    func dragAsksForTheDataOnceAndPutsEachTypeOnTheItem() async throws {
        let fixture = Fixture()
        let item = provider(["public.utf8-plain-text": Data("text".utf8), "public.png": Data([1, 2]), "public.pdf": nil])
        fixture.drag(item)
        fixture.drag(item)
        try await wait { !fixture.sessions.isEmpty }
        fixture.drag(item)
        try await settle()

        #expect(fixture.asked == 1)
        try #require(fixture.sessions.count == 1)
        let dragged = try #require(fixture.sessions[0].first)
        #expect(dragged.draggingFrame.width > 0 && dragged.draggingFrame.height > 0)
        let written = try #require(dragged.item as? NSPasteboardItem)
        #expect(written.data(forType: .init(rawValue: "public.utf8-plain-text")) == Data("text".utf8))
        #expect(written.data(forType: .init(rawValue: "public.png")) == Data([1, 2]))
        #expect(written.data(forType: .init(rawValue: "public.pdf")) == nil)
    }

    @Test
    func fileURLIsDraggedAsTheURL() async throws {
        let fixture = Fixture()
        let url = URL(fileURLWithPath: "/nonexistent/font.ttf")
        fixture.drag(NSItemProvider(item: url as NSURL, typeIdentifier: "public.file-url"))
        try await wait { !fixture.sessions.isEmpty }

        let written = try #require(fixture.sessions.first?.first?.item as? NSPasteboardItem)
        #expect(written.data(forType: .init(rawValue: "public.file-url")) == Data(url.absoluteString.utf8))
    }

    @Test
    func nothingStartsWhenNothingLoadsOrTheButtonIsUp() async throws {
        let fixture = Fixture()
        fixture.drag(provider(["public.png": nil]))
        try await settle()
        fixture.source.released()
        fixture.isButtonDown = false
        fixture.drag(provider(["public.png": Data([1])]))
        try await settle()
        #expect(fixture.sessions.isEmpty)
    }

    @Test
    func loadThatFinishesAfterANewerPressStartsNothing() async throws {
        let fixture = Fixture()
        let held = HeldLoad()
        fixture.drag(heldProvider(held))
        try await wait { held.finish != nil }
        fixture.source.released()
        fixture.drag(from: CGPoint(x: 1, y: 1), NSItemProvider())
        let finish = try #require(held.finish)
        finish()
        try await settle()
        #expect(fixture.sessions.isEmpty)
    }

    @Test
    func endOfTheSessionResetsTheRecognizerForTheNextPress() async throws {
        let fixture = Fixture()
        let recognizer = CountingRecognizer(eventBridge: EventBindingBridge())
        try #require(fixture.window.contentView).addGestureRecognizer(recognizer)
        fixture.drag(provider(["public.png": Data([1])]))
        try await wait { !fixture.sessions.isEmpty }
        let before = recognizer.resets
        fixture.source.sessionEnded()

        #expect(recognizer.resets > before)
        #expect(recognizer.isEnabled)
        // The same place again is a new press.
        fixture.drag(provider(["public.png": Data([1])]))
        #expect(fixture.asked == 2)
    }

    @Test
    func clickAsksForNothingAndAMovedPressAsksOnce() async throws {
        let forced = Semantics.forced.sdk
        Semantics.forced.sdk = .v6
        defer { Semantics.forced.sdk = forced }
        let counter = Counter()
        let host = NSHostingView(
            rootView: Color.red
                .frame(width: 200, height: 200)
                .onDrag {
                    counter.count += 1
                    return NSItemProvider()
                } preview: {
                    Color.blue.frame(width: 10, height: 10)
                }
        )
        let hosted = Hosted(host)
        defer { hosted.window.close() }
        try await settle()

        try hosted.send(.leftMouseDown, x: 100)
        try hosted.send(.leftMouseUp, x: 100)
        try await settle()
        #expect(counter.count == 0)

        try hosted.send(.leftMouseDown, x: 100)
        try hosted.send(.leftMouseDragged, x: 120)
        try hosted.send(.leftMouseDragged, x: 140)
        try await wait { counter.count > 0 }
        try hosted.send(.leftMouseUp, x: 140)
        try await settle()
        #expect(counter.count == 1)
    }

    @Test
    func pressThatASessionTookDoesNotEatTheNextClick() async throws {
        let forced = Semantics.forced.sdk
        Semantics.forced.sdk = .v6
        defer { Semantics.forced.sdk = forced }
        let counter = Counter()
        let host = NSHostingView(
            rootView: Color.red
                .frame(width: 200, height: 200)
                .onTapGesture { counter.count += 1 }
        )
        host.frame = NSRect(x: 0, y: 0, width: 200, height: 200)
        let container = NSView(frame: host.frame)
        container.addSubview(host)
        let hosted = Hosted(container)
        defer { hosted.window.close() }
        // Beside the host, not inside it, as for a press in a host within the dragged view.
        let fixture = Fixture()
        fixture.view.frame = .zero
        container.addSubview(fixture.view)
        try await settle()

        try hosted.send(.leftMouseDown)
        fixture.drag(provider(["public.png": Data([1])]))
        try await wait { !fixture.sessions.isEmpty }
        try #require(fixture.sessions.count == 1)
        fixture.source.sessionEnded()

        try hosted.send(.leftMouseDown)
        try hosted.send(.leftMouseUp)
        try await wait { counter.count > 0 }
        #expect(counter.count == 1)
    }

    @Test
    func loadThatFinishesAfterAnotherSourcesSessionStartsNothing() async throws {
        let outer = Fixture()
        let inner = Fixture()
        let held = HeldLoad()
        outer.drag(heldProvider(held))
        try await wait { held.finish != nil }
        inner.drag(provider(["public.png": Data([1])]))
        try await wait { !inner.sessions.isEmpty }
        inner.source.sessionEnded()
        let finish = try #require(held.finish)
        finish()
        try await settle()
        #expect(outer.sessions.isEmpty)
    }
}
#endif
