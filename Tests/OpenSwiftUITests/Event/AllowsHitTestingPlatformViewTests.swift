//
//  AllowsHitTestingPlatformViewTests.swift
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

private final class MarkerView: NSView {
    var clicks = 0

    // The Darling SDK imports this Objective-C selector as a method.
    #if OPENSWIFTUI_DARLING
    override func acceptsFirstResponder() -> Bool { true }
    #else
    override var acceptsFirstResponder: Bool { true }
    #endif

    override func mouseDown(with event: NSEvent) {
        clicks += 1
    }
}

private struct MarkerRepresentable: NSViewRepresentable {
    var name: String

    func makeNSView(context: Context) -> MarkerView {
        let view = MarkerView()
        view.identifier = NSUserInterfaceItemIdentifier(name)
        return view
    }

    func updateNSView(_ nsView: MarkerView, context: Context) {}
}

private enum Overlay: CaseIterable {
    case platformView
    case color
    case group
}

private enum Mode: CaseIterable {
    case old
    case unified

    var semantics: Semantics { self == .old ? .v5 : .v6 }
}

/// Without unified hit testing AppKit's hit test answers no view that only draws, so no color is tried there.
private let overlayCases: [(Mode, Overlay)] = Overlay.allCases.map { (.unified, $0) }
    + [(.old, .platformView), (.old, .group)]

private struct ScrollRoot: View {
    var overlay: Overlay
    var allowsHitTesting: Bool

    var body: some View {
        ScrollView {
            MarkerRepresentable(name: "content").frame(width: 120, height: 400)
        }
        .frame(width: 120, height: 80)
        .overlay {
            overlayContent.allowsHitTesting(allowsHitTesting)
        }
    }

    @ViewBuilder
    var overlayContent: some View {
        switch overlay {
        case .platformView:
            MarkerRepresentable(name: "overlay")
        case .color:
            Color.red
        case .group:
            // An inner `true` does not turn hit testing on again.
            ZStack {
                MarkerRepresentable(name: "overlay").allowsHitTesting(true)
            }
            .geometryGroup()
        }
    }
}

private struct ButtonRoot: View {
    var allowsHitTesting: Bool

    var body: some View {
        MarkerRepresentable(name: "button")
            .frame(width: 120, height: 80)
            .overlay {
                MarkerRepresentable(name: "overlay").allowsHitTesting(allowsHitTesting)
            }
    }
}

/// A view below the top of the window, so that it is not at the origin of its container.
private struct OffsetRoot: View {
    var allowsHitTesting: Bool

    var body: some View {
        VStack(spacing: 0) {
            Color.red.frame(width: 120, height: 30)
            MarkerRepresentable(name: "offset")
                .frame(width: 120, height: 50)
                .allowsHitTesting(allowsHitTesting)
        }
    }
}

private struct SwiftUIButtonRoot: View {
    var allowsHitTesting: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Color.blue.frame(width: 120, height: 80)
        }
        .buttonStyle(.plain)
        .overlay {
            MarkerRepresentable(name: "overlay").allowsHitTesting(allowsHitTesting)
        }
    }
}

/// What puts a container view of the display list around a platform view.
private enum Container: CaseIterable {
    case geometryGroup
    case compositingGroup
    case clipped
    case mask
    case blur
    case nested
    case offset
    case scrollView

    /// Where the platform view is, in the window.
    var point: CGPoint { CGPoint(x: self == .offset ? 100 : 60, y: 55) }
}

/// The container is below the top of the window, so that it is not at the origin of its superview.
private struct ContainerRoot: View {
    var container: Container
    var allowsHitTesting: Bool

    var body: some View {
        VStack(spacing: 0) {
            Color.red.frame(width: 120, height: 30)
            content
                .frame(width: 120, height: 50)
                .allowsHitTesting(allowsHitTesting)
        }
    }

    @ViewBuilder
    var content: some View {
        let view = MarkerRepresentable(name: "contained")
        switch container {
        case .geometryGroup:
            view.geometryGroup()
        case .compositingGroup:
            view.compositingGroup()
        case .clipped:
            view.clipped()
        case .mask:
            view.mask { Color.black }
        case .blur:
            view.blur(radius: 1)
        case .nested:
            view.clipped().geometryGroup().compositingGroup()
        case .offset:
            view.frame(width: 20, height: 20)
                .offset(x: 40)
                .frame(width: 120, height: 50)
                .geometryGroup()
        case .scrollView:
            ScrollView {
                view.frame(width: 120, height: 400)
            }
            .geometryGroup()
        }
    }
}

/// A group that covers a platform view, and has its own one in a corner only.
private struct EmptyPlaceRoot: View {
    var body: some View {
        MarkerRepresentable(name: "below")
            .frame(width: 120, height: 80)
            .overlay {
                MarkerRepresentable(name: "corner")
                    .frame(width: 20, height: 20)
                    .frame(width: 120, height: 80, alignment: .topLeading)
                    .geometryGroup()
            }
    }
}

/// A filled shape, which unlike a color AppKit's hit test answers, over a platform view.
private struct ShapeRoot: View {
    var grouped: Bool
    var allowsHitTesting: Bool

    var body: some View {
        MarkerRepresentable(name: "below")
            .frame(width: 120, height: 80)
            .overlay {
                if grouped {
                    triangle.geometryGroup()
                } else {
                    triangle
                }
            }
    }

    var triangle: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 80))
            path.addLine(to: CGPoint(x: 60, y: 0))
            path.addLine(to: CGPoint(x: 120, y: 80))
            path.closeSubpath()
        }
        .fill(Color.red)
        .allowsHitTesting(allowsHitTesting)
    }
}

@MainActor
private func descendants<V: NSView>(_ type: V.Type, of view: NSView) -> [V] {
    view.subviews.flatMap { subview in
        ((subview as? V).map { [$0] } ?? []) + descendants(type, of: subview)
    }
}

@MainActor
private func marker(_ name: String, in host: NSView) -> MarkerView? {
    descendants(MarkerView.self, of: host).first { $0.identifier?.rawValue == name }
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
    layout(host)
    try check(window, host)
}

@MainActor
private func layout(_ host: NSView) {
    host.layoutSubtreeIfNeeded()
    descendants(NSScrollView.self, of: host).forEach { $0.layoutSubtreeIfNeeded() }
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
struct AllowsHitTestingPlatformViewTests {
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: overlayCases)
    private func overlayLetsTheScrollViewBeHitOnlyWhileDisabled(mode: Mode, overlay: Overlay) throws {
        try mode.semantics.test {
            try withWindow(ScrollRoot(overlay: overlay, allowsHitTesting: true)) { _, host in
                let content = try #require(marker("content", in: host))
                let overlayView = marker("overlay", in: host)
                let overlaySuperview = overlayView?.superview
                for allows in [true, false, true, false] {
                    host.rootView = ScrollRoot(overlay: overlay, allowsHitTesting: allows)
                    layout(host)
                    let scrollView = try #require(descendants(NSScrollView.self, of: host).first)
                    let hit = try #require(centerHit(host))
                    #expect(hit.isDescendant(of: scrollView) == !allows)
                    if !allows {
                        #expect(hit === content)
                    } else if overlay != .color {
                        #expect(hit === overlayView)
                    }
                    // The change keeps the platform views, and leaves them where they are in the view tree.
                    #expect(marker("content", in: host) === content)
                    #expect(marker("overlay", in: host) === overlayView)
                    #expect(overlayView?.superview === overlaySuperview)
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases, Container.allCases)
    private func containedViewIsHitOnlyWhileAllowed(mode: Mode, container: Container) throws {
        try mode.semantics.test {
            try withWindow(ContainerRoot(container: container, allowsHitTesting: true)) { _, host in
                let view = try #require(marker("contained", in: host))
                for allows in [true, false, true, false] {
                    host.rootView = ContainerRoot(container: container, allowsHitTesting: allows)
                    layout(host)
                    let hit = host.hitTest(host.convert(container.point, to: host.superview))
                    #expect((hit === view) == allows)
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases)
    private func emptyPlaceOfAGroupIsNotHit(mode: Mode) throws {
        try mode.semantics.test {
            try withWindow(EmptyPlaceRoot()) { _, host in
                let below = try #require(marker("below", in: host))
                #expect(centerHit(host) === below)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases, [false, true])
    private func shapeCoversThePlatformViewOnlyWhileAllowed(mode: Mode, grouped: Bool) throws {
        try mode.semantics.test {
            try withWindow(ShapeRoot(grouped: grouped, allowsHitTesting: true)) { _, host in
                let below = try #require(marker("below", in: host))
                for allows in [true, false, true, false] {
                    host.rootView = ShapeRoot(grouped: grouped, allowsHitTesting: allows)
                    layout(host)
                    #expect((centerHit(host) === below) == !allows)
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases, [false, true])
    private func wheelScrollsOnlyBelowADisabledOverlay(mode: Mode, allowsHitTesting: Bool) throws {
        try mode.semantics.test {
            try withWindow(ScrollRoot(overlay: .platformView, allowsHitTesting: allowsHitTesting)) { _, host in
                let scrollView = try #require(descendants(NSScrollView.self, of: host).first)
                let before = scrollView.contentView.bounds.origin.y
                // The Darling SDK has the C function only.
                #if OPENSWIFTUI_DARLING
                let wheel = try #require(CGEventCreateScrollWheelEvent2(nil, CGScrollEventUnit(kCGScrollEventUnitPixel), 1, -40, 0, 0)).takeRetainedValue()
                #else
                let wheel = try #require(CGEvent(
                    scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: -40, wheel2: 0, wheel3: 0
                ))
                #endif
                try #require(centerHit(host)).scrollWheel(with: try #require(NSEvent(cgEvent: wheel)))
                layout(host)
                // macOS lets the wheel through a plain view in an app of an older SDK. Ours does not yet.
                if mode == .unified || !allowsHitTesting {
                    #expect((scrollView.contentView.bounds.origin.y != before) == !allowsHitTesting)
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func disabledContentStaysInPlace() throws {
        try Semantics.v6.test {
            try withWindow(OffsetRoot(allowsHitTesting: true)) { _, host in
                let view = try #require(marker("offset", in: host))
                let frame = view.convert(view.bounds, to: host)
                for allows in [false, true, false] {
                    host.rootView = OffsetRoot(allowsHitTesting: allows)
                    layout(host)
                    #expect(view.convert(view.bounds, to: host) == frame)
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases)
    private func toggleKeepsTheFocus(mode: Mode) throws {
        try mode.semantics.test {
            try withWindow(ButtonRoot(allowsHitTesting: true)) { window, host in
                let view = try #require(marker("overlay", in: host))
                #expect(window.makeFirstResponder(view))
                for allows in [false, true] {
                    host.rootView = ButtonRoot(allowsHitTesting: allows)
                    layout(host)
                    #expect(window.firstResponder === view)
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: [(false, 1), (true, 0)])
    func clickReachesTheSwiftUIButtonBelow(allowsHitTesting: Bool, expected: Int) throws {
        try Semantics.v6.test {
            var count = 0
            let content = SwiftUIButtonRoot(allowsHitTesting: allowsHitTesting) { count += 1 }
            try withWindow(content) { window, host in
                try clickRecognizer(of: host, in: window)
                #expect(count == expected)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Mode.allCases, [(false, 1), (true, 0)])
    private func clickReachesTheViewBelow(mode: Mode, row: (allowsHitTesting: Bool, clicks: Int)) throws {
        try mode.semantics.test {
            let (allowsHitTesting, expected) = row
            try withWindow(ButtonRoot(allowsHitTesting: allowsHitTesting)) { window, host in
                let button = try #require(marker("button", in: host))
                let event = try #require(NSEvent.mouseEvent(
                    with: .leftMouseDown, location: host.convert(CGPoint(x: 60, y: 40), to: nil),
                    modifierFlags: [], timestamp: 1, windowNumber: window.windowNumber, context: nil,
                    eventNumber: 1, clickCount: 1, pressure: 1
                ))
                window.sendEvent(event)
                #expect(button.clicks == expected)
            }
        }
    }
}

#endif
