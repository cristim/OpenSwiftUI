//
//  ToolbarModifierTests.swift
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

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct ToolbarModifierTests {
    @Test
    func nestedAndSiblingModifiersKeepAllItemsInnerFirst() {
        let nested = Color.red
            .toolbar { ToolbarItem(placement: .navigation) { Color.red } }
            .toolbar { ToolbarItem(placement: .destructiveAction) { Color.red } }
        let sibling = Color.blue
            .toolbar { ToolbarItem(placement: .confirmationAction) { Color.blue } }
        let root = VStack {
            nested
            sibling
        }
        .toolbar { ToolbarItem(placement: .automatic) { Color.green } }

        let host = NSHostingView(rootView: root)
        let items = Update.ensure {
            host.viewGraph.addPreference(ToolbarPreferenceKey.self)
            host.updateGraph()
            return host.viewGraph.preferenceValues()[ToolbarPreferenceKey.self].value
        }

        #expect(items.map(\.element.placement) == [
            .navigation,
            .destructiveAction,
            .confirmationAction,
            .automatic,
        ])
    }
}
#endif
