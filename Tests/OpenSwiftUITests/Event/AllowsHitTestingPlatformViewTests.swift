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

@MainActor
struct AllowsHitTestingPlatformViewTests {
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: Overlay.allCases)
    private func overlayLetsTheScrollViewBeHitOnlyWhileDisabled(overlay: Overlay) throws {
        try Semantics.v6.test {
            try withWindow(ScrollRoot(overlay: overlay, allowsHitTesting: true)) { _, host in
                let content = try #require(marker("content", in: host))
                let overlayView = marker("overlay", in: host)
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
                    // The change moves the platform views, but keeps them.
                    #expect(marker("content", in: host) === content)
                    #expect(marker("overlay", in: host) === overlayView)
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: [(false, 1), (true, 0)])
    func clickReachesTheViewBelow(allowsHitTesting: Bool, expected: Int) throws {
        try Semantics.v6.test {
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
