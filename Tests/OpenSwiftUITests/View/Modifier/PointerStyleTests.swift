// Copyright (C) 2026 Darling contributors

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

@MainActor
struct PointerStyleTests {
    @Test
    func linkIsThePointingHand() {
        #expect(PointerStyle.link.cursor == .pointingHand)
    }

    @Test
    func theCursorCoversTheViewAndFollowsTheStyle() throws {
        func content(_ style: PointerStyle?) -> some View {
            Color.red.frame(width: 40, height: 20).pointerStyle(style)
        }
        _ = NSApplication.shared
        let host = NSHostingView(rootView: content(.link))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        host.layoutSubtreeIfNeeded()
        let view = try #require(cursorView(in: host))
        #expect(view.cursor == .pointingHand)
        #expect(view.convert(view.bounds, to: host) == CGRect(x: 30, y: 40, width: 40, height: 20))
        #expect(view.hitTest(CGPoint(x: 5, y: 5)) == nil)

        host.rootView = content(nil)
        host.layoutSubtreeIfNeeded()
        #expect(cursorView(in: host) === view)
        #expect(view.cursor == nil)
    }

    private func cursorView(in view: NSView) -> CursorArea.CursorView? {
        view as? CursorArea.CursorView ?? view.subviews.lazy.compactMap(cursorView).first
    }
}
#endif
