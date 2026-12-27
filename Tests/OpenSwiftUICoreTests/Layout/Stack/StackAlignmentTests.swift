// Copyright (C) 2026 Darling contributors

import Foundation
import OpenAttributeGraphShims
import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct StackAlignmentTests {
    private enum Marked: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { .zero }
    }

    private func graph<Content: View>(_ content: Content) -> ViewGraph {
        let graph = ViewGraph(rootViewType: Content.self, requestedOutputs: [.layout])
        graph.instantiateOutputs()
        graph.setRootView(content)
        graph.setProposedSize(CGSize(width: 100, height: 100))
        return graph
    }

    @Test
    func aStackHasTheGuidesOfItsChildrenInItsOwnCoordinates() {
        let guide = HorizontalAlignment(Marked.self)
        let row = graph(HStack(spacing: 5) {
            Color.red.frame(width: 60, height: 10)
            Color.red.frame(width: 35, height: 10).alignmentGuide(guide) { _ in 2 }
        })
        #expect(row.explicitAlignment(of: guide, at: CGSize(width: 100, height: 10)) == 67)
    }

    @Test
    func aColumnHasTheBaselinesOfItsFirstAndLastChild() {
        let column = graph(VStack(spacing: 5) {
            Color.red.frame(width: 10, height: 20)
                .alignmentGuide(.firstTextBaseline) { _ in 15 }
                .alignmentGuide(.lastTextBaseline) { _ in 15 }
            Color.red.frame(width: 10, height: 20)
                .alignmentGuide(.firstTextBaseline) { _ in 10 }
                .alignmentGuide(.lastTextBaseline) { _ in 10 }
        })
        let size = CGSize(width: 10, height: 45)
        #expect(column.explicitAlignment(of: .firstTextBaseline, at: size) == 15)
        #expect(column.explicitAlignment(of: .lastTextBaseline, at: size) == 35)
    }
}
