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
}

#endif
