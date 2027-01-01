//
//  RepresentableHitTestingTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

private struct HitTestPlainRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private struct HitTestButtonRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSButton { NSButton(title: "Go", target: nil, action: nil) }
    func updateNSView(_ nsView: NSButton, context: Context) {}
}

private final class HitTestMouseDownView: NSView {
    override func mouseDown(with event: NSEvent) {}
}

private struct HitTestMouseDownRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> HitTestMouseDownView { HitTestMouseDownView() }
    func updateNSView(_ nsView: HitTestMouseDownView, context: Context) {}
}

/// A button covered by a label, so that the label is what AppKit hits.
private struct HitTestLabeledButtonRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(title: "", target: nil, action: nil)
        let label = NSTextField(labelWithString: "Go")
        label.frame = button.bounds
        label.autoresizingMask = [.width, .height]
        button.addSubview(label)
        return button
    }

    func updateNSView(_ nsView: NSButton, context: Context) {}
}

private struct HitTestImageRepresentable: NSViewRepresentable {
    var isEditable = false

    func makeNSView(context: Context) -> NSImageView {
        let view = NSImageView()
        view.isEditable = isEditable
        return view
    }

    func updateNSView(_ nsView: NSImageView, context: Context) {}
}

/// Takes the release from the queue in its own loop, as a control, a menu or a modal session does.
private final class HitTestLoopView: NSView {
    var mode = RunLoop.Mode.eventTracking

    override func mouseDown(with event: NSEvent) {
        _ = NSApplication.shared.nextEvent(
            matching: .leftMouseUp, until: Date(timeIntervalSinceNow: 1), inMode: mode, dequeue: true
        )
    }
}

private struct HitTestLoopRepresentable: NSViewRepresentable {
    let mode: RunLoop.Mode

    func makeNSView(context: Context) -> HitTestLoopView {
        let view = HitTestLoopView()
        view.mode = mode
        return view
    }

    func updateNSView(_ nsView: HitTestLoopView, context: Context) {}
}

private struct HitTestRoot<Content: View>: View {
    var content: Content

    var body: some View {
        content.frame(width: 120, height: 80, alignment: .topLeading)
    }
}

@MainActor
private func hitTestPlatformHost(in view: NSView) -> (any AnyPlatformViewHost)? {
    if let host = view as? any AnyPlatformViewHost {
        return host
    }
    return view.subviews.lazy.compactMap { hitTestPlatformHost(in: $0) }.first
}

@MainActor
private final class TapCounter {
    var count = 0
}

@MainActor
private var representableClickTime: TimeInterval = 0

/// Hosts `content` at the top left of a 120 by 80 window.
@MainActor
private func withHitTestHost<Content: View>(
    _ content: Content,
    check: (NSWindow, NSHostingView<HitTestRoot<Content>>) throws -> Void
) throws {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: HitTestRoot(content: content))
    host.sizingOptions = []
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    try check(window, host)
}

/// Sends a click to the gesture recognizer only, so that no view starts a tracking loop.
@MainActor
private func clickRecognizer(of host: NSView, in window: NSWindow, at point: CGPoint) throws {
    let recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
    let location = host.convert(point, to: nil)
    // Seconds apart, so that two clicks never count as a double click.
    representableClickTime += 2
    let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated().map { index, type in
        try #require(NSEvent.mouseEvent(
            with: type, location: location, modifierFlags: [],
            timestamp: representableClickTime + Double(index) / 10,
            windowNumber: window.windowNumber, context: nil, eventNumber: index + 1, clickCount: 1,
            pressure: index == 0 ? 1 : 0
        ))
    }
    Update.perform {
        recognizer.mouseDown(with: events[0])
        recognizer.mouseUp(with: events[1])
    }
}

@MainActor
private func mouseEvent(
    _ type: NSEvent.EventType, at point: CGPoint, of host: NSView, in window: NSWindow, clickCount: Int = 1
) throws -> NSEvent {
    try #require(NSEvent.mouseEvent(
        with: type, location: host.convert(point, to: nil), modifierFlags: [],
        timestamp: Double(DispatchTime.now().uptimeNanoseconds) / 1e9, windowNumber: window.windowNumber,
        context: nil, eventNumber: 0, clickCount: clickCount, pressure: 1
    ))
}

@MainActor
private func send(
    _ type: NSEvent.EventType, to host: NSView, in window: NSWindow, at point: CGPoint, clickCount: Int = 1
) throws {
    window.sendEvent(try mouseEvent(type, at: point, of: host, in: window, clickCount: clickCount))
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
}

@MainActor
private func sendClick(to host: NSView, in window: NSWindow, at point: CGPoint, clickCount: Int = 1) throws {
    try send(.leftMouseDown, to: host, in: window, at: point, clickCount: clickCount)
    try send(.leftMouseUp, to: host, in: window, at: point, clickCount: clickCount)
}

/// Clicks a view that takes the release from the queue, so it is put there first.
@MainActor
private func sendLostClick(to host: NSView, in window: NSWindow, at point: CGPoint) throws {
    NSApplication.shared.postEvent(try mouseEvent(.leftMouseUp, at: point, of: host, in: window), atStart: true)
    try send(.leftMouseDown, to: host, in: window, at: point)
}

/// A card with `view` on its left half and nothing but its background on the right.
private struct HitTestCard<Content: View>: View {
    var view: Content

    var body: some View {
        HStack(spacing: 0) {
            view.frame(width: 40, height: 40)
            Color.clear.frame(width: 40, height: 40)
        }
        .background(Color.red)
    }
}

@MainActor
struct RepresentableHitTestingTests {
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func clickAfterALostReleaseFiresTheTapOnce() throws {
        try Semantics.v5.test {
            @MainActor func check(_ view: some View) throws {
                let taps = TapCounter()
                let content = HitTestCard(view: view).onTapGesture { taps.count += 1 }
                try withHitTestHost(content) { window, host in
                    for click in 1 ... 2 {
                        try sendLostClick(to: host, in: window, at: CGPoint(x: 20, y: 20))
                        #expect(taps.count == click - 1)
                        try sendClick(to: host, in: window, at: CGPoint(x: 60, y: 20))
                        #expect(taps.count == click)
                    }
                }
            }
            try check(HitTestButtonRepresentable())
            try check(HitTestLoopRepresentable(mode: .eventTracking))
            try check(HitTestLoopRepresentable(mode: .modalPanel))
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func doubleTapCountsAfreshAfterALostRelease() throws {
        try Semantics.v5.test {
            let taps = TapCounter()
            let content = HitTestCard(view: HitTestButtonRepresentable())
                .onTapGesture(count: 2) { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try sendLostClick(to: host, in: window, at: CGPoint(x: 20, y: 20))
                try sendClick(to: host, in: window, at: CGPoint(x: 60, y: 20))
                #expect(taps.count == 0)
                try sendClick(to: host, in: window, at: CGPoint(x: 60, y: 20), clickCount: 2)
                #expect(taps.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func secondButtonDoesNotGiveUpTheOpenPress() throws {
        try Semantics.v5.test {
            let content = Color.red.frame(width: 80, height: 40)
                .gesture(DragGesture(minimumDistance: 0))
            try withHitTestHost(content) { window, host in
                let recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
                try send(.leftMouseDown, to: host, in: window, at: CGPoint(x: 20, y: 20))
                try send(.leftMouseDragged, to: host, in: window, at: CGPoint(x: 40, y: 20))
                let state = recognizer.state
                try send(.rightMouseDown, to: host, in: window, at: CGPoint(x: 40, y: 20))
                try send(.rightMouseUp, to: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(recognizer.state == state)
                try send(.leftMouseUp, to: host, in: window, at: CGPoint(x: 40, y: 20))
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func lostReleaseInOneWindowLeavesTheOtherAlone() throws {
        try Semantics.v5.test {
            let first = TapCounter()
            let second = TapCounter()
            let content = HitTestCard(view: HitTestButtonRepresentable())
            try withHitTestHost(content.onTapGesture { first.count += 1 }) { window, host in
                try sendLostClick(to: host, in: window, at: CGPoint(x: 20, y: 20))
                try withHitTestHost(content.onTapGesture { second.count += 1 }) { other, otherHost in
                    try sendClick(to: otherHost, in: other, at: CGPoint(x: 60, y: 20))
                    #expect(second.count == 1)
                }
                try sendClick(to: host, in: window, at: CGPoint(x: 60, y: 20))
                #expect(first.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func tapOnOffsetRepresentable() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestPlainRepresentable()
                .frame(width: 40, height: 20)
                .offset(x: 60, y: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 80, y: 50))
                #expect(taps.count == 1)
                // Where the view would be without the offset, and beside it.
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 112, y: 50))
                #expect(taps.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func tapOnRepresentableInContainer() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HStack(spacing: 0) {
                Color.clear.frame(width: 50, height: 20)
                HitTestPlainRepresentable()
                    .frame(width: 40, height: 20)
                    .onTapGesture { taps.count += 1 }
            }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 70, y: 10))
                #expect(taps.count == 1)
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 70, y: 60))
                #expect(taps.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func nativeButtonKeepsItsClick() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestButtonRepresentable()
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                let center = CGPoint(x: 40, y: 20)
                let hit = host.hitTest(host.convert(center, to: host.superview))
                #expect(hit is NSButton)
                try clickRecognizer(of: host, in: window, at: center)
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: [(false, 1), (true, 0)])
    func disabledRepresentableIgnoresTaps(disabled: Bool, expected: Int) throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestPlainRepresentable()
                .frame(width: 40, height: 20)
                .onTapGesture { taps.count += 1 }
                .disabled(disabled)
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                #expect(taps.count == expected)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: [(false, 1), (true, 0)])
    func onlyAnEditableImageViewKeepsItsClick(isEditable: Bool, expected: Int) throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestImageRepresentable(isEditable: isEditable)
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(taps.count == expected)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func viewHandlingMouseDownKeepsItsClick() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestMouseDownRepresentable()
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func labelInsideControlLeavesTheClickToTheControl() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestLabeledButtonRepresentable()
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                let point = CGPoint(x: 40, y: 20)
                #expect(host.hitTest(host.convert(point, to: host.superview)) is NSTextField)
                try clickRecognizer(of: host, in: window, at: point)
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func movedRepresentableIsHitAtItsNewPlace() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            @MainActor func content(x: CGFloat) -> some View {
                HitTestPlainRepresentable()
                    .frame(width: 40, height: 20)
                    .offset(x: x)
                    .onTapGesture { taps.count += 1 }
            }
            try withHitTestHost(content(x: 0)) { window, host in
                host.rootView = HitTestRoot(content: content(x: 60))
                host.layoutSubtreeIfNeeded()
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                #expect(taps.count == 0)
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 80, y: 10))
                #expect(taps.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func shapeAboveControlTakesTheTap() throws {
        try Semantics.v6.test {
            let below = TapCounter()
            let above = TapCounter()
            let content = ZStack {
                HitTestButtonRepresentable()
                    .onTapGesture { below.count += 1 }
                Rectangle()
                    .onTapGesture { above.count += 1 }
            }
            .frame(width: 80, height: 40)
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(above.count == 1)
                #expect(below.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func gestureRecognizerKeepsItsClick() throws {
        struct RecognizerView: NSViewRepresentable {
            func makeNSView(context: Context) -> NSView {
                let view = NSView(frame: .zero)
                view.addGestureRecognizer(NSClickGestureRecognizer(target: nil, action: nil))
                return view
            }
            func updateNSView(_ view: NSView, context: Context) {}
        }
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = RecognizerView()
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func responderNeedsUnifiedHitTesting() throws {
        let content = HitTestPlainRepresentable().frame(width: 40, height: 20)
        try Semantics.v5.test {
            try withHitTestHost(content) { _, host in
                let platformHost = try #require(hitTestPlatformHost(in: host))
                let missing = platformHost.responder == nil
                #expect(missing)
            }
        }
        try Semantics.v6.test {
            try withHitTestHost(content) { _, host in
                let platformHost = try #require(hitTestPlatformHost(in: host))
                let present = platformHost.responder != nil
                #expect(present)
            }
        }
    }
}
#endif
