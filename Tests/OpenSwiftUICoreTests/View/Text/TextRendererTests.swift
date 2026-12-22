//
//  TextRendererTests.swift
//  OpenSwiftUICoreTests

import Foundation
import OpenAttributeGraphShims
import OpenSwiftUICore
import Testing

@MainActor
private final class DrawCounter {
    var count = 0
}

// No sizeThatFits or displayPadding: compiling this checks the defaults.
private struct CountingRenderer: TextRenderer {
    let counter: DrawCounter

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        MainActor.assumeIsolated { counter.count += 1 }
    }
}

@MainActor
struct TextRendererTests {
    private func displayList<Content: View>(_ content: Content) -> String {
        let graph = ViewGraph(rootViewType: Content.self, requestedOutputs: [.layout, .displayList])
        graph.instantiateOutputs()
        graph.setRootView(content)
        graph.setProposedSize(CGSize(width: 100, height: 100))
        let (displayList, _) = graph.displayList()
        // These counters differ between any two graphs.
        return displayList.description.replacingOccurrences(
            of: "(#:identity|#:version|content-seed) \\d+",
            with: "$1",
            options: .regularExpression
        )
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func textIsDrawnAsWithoutTheRenderer() {
        let counter = DrawCounter()
        let plain = displayList(Text(verbatim: "Ag"))
        let rendered = displayList(Text(verbatim: "Ag").textRenderer(CountingRenderer(counter: counter)))
        #expect(plain.contains("(item"))
        #expect(rendered == plain)
        #expect(counter.count == 0)
    }
}
