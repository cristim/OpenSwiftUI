//
//  DrawingGroupEffectTests.swift
//  OpenSwiftUITests

import Foundation
import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct DrawingGroupEffectTests {
    @Test(arguments: [false, true])
    func drawingGroupLeavesTheDisplayListAsItWas(opaque: Bool) {
        let content = VStack {
            Color.red
            Color.blue.opacity(0.5)
        }
        let plain = displayList(of: content)
        #expect(!plain.isEmpty)
        #expect(displayList(of: content.drawingGroup(opaque: opaque)) == plain)
    }

    /// The minimal description, without the identities, which differ between graphs.
    private func displayList<Content: View>(of content: Content) -> String {
        let graph = ViewGraph(rootViewType: Content.self, requestedOutputs: [.displayList])
        graph.instantiateOutputs()
        graph.setRootView(content)
        graph.setProposedSize(CGSize(width: 100, height: 100))
        let (list, _) = graph.displayList()
        #expect(!list.items.isEmpty)
        return list.minimalDescription
            .replacingOccurrences(of: "I:[0-9]+", with: "I", options: .regularExpression)
    }
}
