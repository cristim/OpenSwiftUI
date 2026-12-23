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
    check: (NSWindow, NSView) throws -> Void
) throws {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content.frame(width: 120, height: 80, alignment: .topLeading))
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
struct RepresentableHitTestingTests {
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

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func disabledRepresentableIgnoresTaps() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestPlainRepresentable()
                .frame(width: 40, height: 20)
                .onTapGesture { taps.count += 1 }
                .disabled(true)
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                #expect(taps.count == 0)
            }
        }
    }
}
#endif
