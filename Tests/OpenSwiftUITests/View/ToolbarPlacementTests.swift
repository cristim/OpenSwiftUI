// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@testable import OpenSwiftUI
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct ToolbarPlacementTests {
    @Test
    func navigationThenPrimaryActionThenAutomaticItems() {
        guard #available(macOS 11.0, *) else { return }
        _ = NSApplication.shared
        let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let items = [ToolbarItemPlacement.automatic, .primaryAction, .navigation].map { placement in
            ToolbarPreferenceKey.Item(
                element: ToolbarElement(placement: placement, view: AnyView(Color.red)),
                environment: EnvironmentValues()
            )
        }
        let bridge = AppKitToolbarBridge()
        bridge.update(items, seed: .empty, in: window)
        // Identifiers end in the item's declaration index.
        #expect(bridge.identifiers.map { $0.rawValue.suffix(2) } == [".2", ".1", ".0"])
        bridge.detach()
    }
}
#endif
