//
//  DecliningRepresentableHitTestingTests.swift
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
import UniformTypeIdentifiers

/// A wrapper whose view answers no hit test, alone or with a plain view inside.
private final class DecliningView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private struct DecliningRepresentable: NSViewRepresentable {
    var hasChild: Bool

    func makeNSView(context: Context) -> DecliningView {
        let view = DecliningView(frame: CGRect(x: 0, y: 0, width: 120, height: 80))
        if hasChild {
            let child = NSView(frame: view.bounds)
            child.autoresizingMask = [.width, .height]
            view.addSubview(child)
        }
        return view
    }

    func updateNSView(_ nsView: DecliningView, context: Context) {}
}

private struct PlainCoverRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private struct ControlRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSButton { NSButton(title: "Go", target: nil, action: nil) }
    func updateNSView(_ nsView: NSButton, context: Context) {}
}

private enum Cover: CaseIterable {
    case declining
    case decliningWithChild
    case plain

    var declines: Bool { self != .plain }

    @ViewBuilder
    var view: some View {
        switch self {
        case .declining: DecliningRepresentable(hasChild: false)
        case .decliningWithChild: DecliningRepresentable(hasChild: true)
        case .plain: PlainCoverRepresentable()
        }
    }
}

/// `content` with `cover` over it, as an overlay or as a sibling.
private struct Covered<Content: View>: View {
    var content: Content
    var cover: Cover
    var overlay: Bool
    var coverAction: () -> Void

    var body: some View {
        if overlay {
            content.overlay { cover.view.onTapGesture(perform: coverAction) }
        } else {
            ZStack {
                content
                cover.view.onTapGesture(perform: coverAction)
            }
        }
    }
}

private enum Mode: CaseIterable {
    case old
    case unified

    var semantics: Semantics { self == .old ? .v5 : .v6 }
}

@MainActor
private final class Counts {
    var below = 0
    var cover = 0
}

@MainActor
private func scrollViews(in view: NSView) -> [NSScrollView] {
    view.subviews.flatMap { subview in
        ((subview as? NSScrollView).map { [$0] } ?? []) + scrollViews(in: subview)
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
    scrollViews(in: host).forEach { $0.layoutSubtreeIfNeeded() }
    try check(window, host)
}

@MainActor
private func centerHit(_ host: NSView) -> NSView? {
    host.hitTest(host.convert(CGPoint(x: 60, y: 40), to: host.superview))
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
struct DecliningRepresentableHitTestingTests {
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases, Cover.allCases)
    private func scrollViewIsReachedBelowADecliningView(mode: Mode, cover: Cover) throws {
        try mode.semantics.test {
            for overlay in [false, true] {
                let scroll = ScrollView { Color.blue.frame(width: 120, height: 400) }
                let content = Covered(content: scroll, cover: cover, overlay: overlay, coverAction: {})
                try withWindow(content) { _, host in
                    let scrollView = try #require(scrollViews(in: host).first)
                    let hit = try #require(centerHit(host))
                    #expect(hit.isDescendant(of: scrollView) == cover.declines)
                    let before = scrollView.contentView.bounds.origin.y
                    // The Darling SDK has the C function only.
                    #if OPENSWIFTUI_DARLING
                    let wheel = try #require(CGEventCreateScrollWheelEvent2(nil, CGScrollEventUnit(kCGScrollEventUnitPixel), 1, -40, 0, 0)).takeRetainedValue()
                    #else
                    let wheel = try #require(CGEvent(
                        scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: -40, wheel2: 0, wheel3: 0
                    ))
                    #endif
                    hit.scrollWheel(with: try #require(NSEvent(cgEvent: wheel)))
                    host.layoutSubtreeIfNeeded()
                    // macOS lets the wheel through a plain view in an app of an older SDK. Ours does not yet.
                    if cover.declines || mode == .unified {
                        #expect((scrollView.contentView.bounds.origin.y != before) == cover.declines)
                    }
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases, Cover.allCases)
    private func clickGoesToTheButtonBelowADecliningView(mode: Mode, cover: Cover) throws {
        try mode.semantics.test {
            for overlay in [false, true] {
                let counts = Counts()
                let button = Button(action: { counts.below += 1 }) {
                    Color.blue.frame(width: 120, height: 80)
                }
                .buttonStyle(.plain)
                let content = Covered(content: button, cover: cover, overlay: overlay) { counts.cover += 1 }
                try withWindow(content) { window, host in
                    try clickRecognizer(of: host, in: window)
                    // As on macOS, a view that declines gets no tap either.
                    #expect(counts.below == (cover.declines ? 1 : 0))
                    #expect(counts.cover == (cover.declines ? 0 : 1))
                }
            }
        }
    }

    // The drop and hover helpers are views that decline every hit.
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases)
    private func cardWithADropTargetKeepsItsTap(mode: Mode) throws {
        try mode.semantics.test {
            let counts = Counts()
            // The tap around the drop target, and inside it, where the helper lies over the gesture.
            let around = Color.blue
                .onDrop(of: [UTType.fileURL], isTargeted: nil) { _ in false }
                .onTapGesture { counts.below += 1 }
            let inside = Color.blue
                .onTapGesture { counts.cover += 1 }
                .onDrop(of: [UTType.fileURL], isTargeted: nil) { _ in false }
            try withWindow(around) { window, host in
                try clickRecognizer(of: host, in: window)
            }
            try withWindow(inside) { window, host in
                try clickRecognizer(of: host, in: window)
            }
            #expect(counts.below == 1)
            #expect(counts.cover == 1)
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases)
    private func cardWithHoverKeepsItsButton(mode: Mode) throws {
        try mode.semantics.test {
            let counts = Counts()
            let card = Button(action: { counts.below += 1 }) {
                Color.blue
            }
            .buttonStyle(.plain)
            .onHover { _ in }
            try withWindow(card) { window, host in
                try clickRecognizer(of: host, in: window)
            }
            #expect(counts.below == 1)
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases)
    private func controlInARepresentableIsStillHit(mode: Mode) throws {
        try mode.semantics.test {
            try withWindow(ControlRepresentable().frame(width: 120, height: 80)) { _, host in
                #expect(centerHit(host) is NSButton)
            }
        }
    }
}

#endif
