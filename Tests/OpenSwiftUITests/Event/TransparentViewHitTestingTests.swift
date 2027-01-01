//
//  TransparentViewHitTestingTests.swift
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

private final class MarkerView: NSView {}

private struct MarkerRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> MarkerView { MarkerView() }
    func updateNSView(_ nsView: MarkerView, context: Context) {}
}

private enum Mode: CaseIterable {
    case old
    case unified

    var semantics: Semantics { self == .old ? .v5 : .v6 }
}

@MainActor
private final class Counts {
    var top = 0
    var below = 0
}

/// A view with a tap gesture and an opacity, alone or over another one.
private struct FaintTap: View {
    var opacity: Double
    var hasBelow: Bool
    var counts: Counts

    var body: some View {
        ZStack {
            if hasBelow {
                Color.blue.onTapGesture { counts.below += 1 }
            }
            Color.red.onTapGesture { counts.top += 1 }.opacity(opacity)
        }
    }
}

/// Sends a click to the gesture recognizer only, so that no view starts a tracking loop.
@MainActor
private func clickRecognizer(of host: NSView, in window: NSWindow) throws {
    let recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
    let location = host.convert(CGPoint(x: 60, y: 40), to: nil)
    let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated().map { index, type in
        try #require(NSEvent.mouseEvent(
            with: type, location: location, modifierFlags: [], timestamp: 1 + Double(index) / 10,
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
private func withWindow<Content: View>(
    _ content: Content,
    check: (NSWindow, NSHostingView<Content>) throws -> Void
) throws {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content)
    host.sizingOptions = []
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    try check(window, host)
}

private struct CoveredScrollView<Cover: View>: View {
    var cover: Cover

    var body: some View {
        ScrollView {
            Color.blue.frame(width: 120, height: 400)
        }
        .frame(width: 120, height: 80)
        .overlay { cover }
    }
}

@MainActor
private func scrollViews(in view: NSView) -> [NSScrollView] {
    view.subviews.flatMap { subview in
        ((subview as? NSScrollView).map { [$0] } ?? []) + scrollViews(in: subview)
    }
}

/// Whether a hit test in the middle of `cover` reaches the scroll view under it.
@MainActor
private func reachesScrollView<Cover: View>(under cover: Cover) throws -> Bool {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: CoveredScrollView(cover: cover))
    host.sizingOptions = []
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    scrollViews(in: host).forEach { $0.layoutSubtreeIfNeeded() }
    let scrollView = try #require(scrollViews(in: host).first)
    let hit = try #require(host.hitTest(host.convert(CGPoint(x: 60, y: 40), to: host.superview)))
    return hit.isDescendant(of: scrollView)
}

@MainActor
struct TransparentViewHitTestingTests {
    @Test(
        .disabled(if: attributeGraphVendor == .oag), .tags(.aigc),
        arguments: [(0.0, true), (0.0005, false), (1.0, false)]
    )
    func colorTakesHitsUnlessItsAlphaIsZero(alpha: Double, reaches: Bool) throws {
        try Semantics.v6.test {
            #expect(try reachesScrollView(under: Color.red.opacity(alpha)) == reaches)
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func clearShapeFillTakesNoHit() throws {
        try Semantics.v6.test {
            #expect(try reachesScrollView(under: Rectangle().fill(Color.clear)))
        }
    }

    // Without unified hit testing AppKit's hit test answers no view that only draws, at any opacity.
    @Test(
        .disabled(if: attributeGraphVendor == .oag), .tags(.aigc),
        arguments: [(0.01, true), (0.3, true), (0.5, true), (0.7, false), (1.0, false)]
    )
    func faintDrawnViewsLetPlatformHitsThrough(opacity: Double, reaches: Bool) throws {
        try Semantics.v6.test {
            let stack = VStack(spacing: 0) {
                Text("cover")
                Color.green
            }
            // Color.opacity would give a color with less alpha, and the view would stay opaque.
            #expect(try reachesScrollView(under: AnyView(Color.green).opacity(opacity)) == reaches)
            #expect(try reachesScrollView(under: stack.opacity(opacity)) == reaches)
            // A clipped group has a container, which carries the opacity.
            #expect(try reachesScrollView(under: stack.clipShape(Circle()).opacity(opacity)) == reaches)
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: [0.01, 0.5])
    func faintPlatformViewKeepsItsHits(opacity: Double) throws {
        try Semantics.v6.test {
            let clipped = MarkerRepresentable().clipShape(Rectangle()).opacity(opacity)
            for content in [AnyView(MarkerRepresentable().opacity(opacity)), AnyView(clipped)] {
                try withWindow(content) { _, host in
                    let hit = host.hitTest(host.convert(CGPoint(x: 60, y: 40), to: host.superview))
                    #expect(hit is MarkerView)
                }
            }
        }
    }

    @Test(
        .disabled(if: attributeGraphVendor == .oag), .tags(.aigc),
        arguments: Mode.allCases, [(0.3, true, 0, 1), (0.7, true, 1, 0), (0.3, false, 1, 0)]
    )
    private func faintTapYieldsOnlyToSomethingBelow(
        mode: Mode,
        row: (opacity: Double, hasBelow: Bool, top: Int, below: Int)
    ) throws {
        try mode.semantics.test {
            let counts = Counts()
            let content = FaintTap(opacity: row.opacity, hasBelow: row.hasBelow, counts: counts)
            try withWindow(content) { window, host in
                try clickRecognizer(of: host, in: window)
                #expect(counts.top == row.top)
                #expect(counts.below == row.below)
            }
        }
    }
}

#endif
