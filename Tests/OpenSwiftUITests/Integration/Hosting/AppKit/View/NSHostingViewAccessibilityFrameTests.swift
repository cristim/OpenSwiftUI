//
//  NSHostingViewAccessibilityFrameTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
struct NSHostingViewAccessibilityFrameTests {
    // Mutation: never flip the global frame (v6 fails), or always (v2 fails).
    @Test(arguments: [Semantics.v2, Semantics.v6])
    func elementFramesAreWhereTheViewsAre(semantics: Semantics) throws {
        try semantics.test {
            let window = NSWindow(
                contentRect: CGRect(x: 100, y: 100, width: 200, height: 300),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            defer { window.close() }
            let host = NSHostingView(rootView: VStack(spacing: 0) {
                Color.red.frame(width: 200, height: 40).accessibilityIdentifier("top")
                Color.blue.frame(width: 200, height: 260).accessibilityIdentifier("bottom")
            })
            host.sizingOptions = []
            window.contentView = host
            host.layoutSubtreeIfNeeded()

            let elements = (host.accessibilityChildren() ?? []).compactMap { $0 as? NSAccessibilityElement }
            for (identifier, local) in [
                ("top", CGRect(x: 0, y: 0, width: 200, height: 40)),
                ("bottom", CGRect(x: 0, y: 40, width: 200, height: 260)),
            ] {
                let element = try #require(elements.first { $0.accessibilityIdentifier() == identifier })
                #expect(element.accessibilityFrame() == window.convertToScreen(host.convert(local, to: nil)))
            }
        }
    }
}
#endif
