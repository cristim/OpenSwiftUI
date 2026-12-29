//
//  ToolbarContentTests.swift
//  OpenSwiftUITests

#if os(macOS)
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct ToolbarContentTests {
    // Only a body: the two static functions are the default ones.
    private struct Items: ToolbarContent {
        var body: some ToolbarContent {
            ToolbarItem(placement: .navigation) { Color.red }
            ToolbarItem(placement: .confirmationAction) { Color.blue }
        }
    }

    @Test
    func defaultWitnessesResolveTheBody() {
        let graph = Graph()
        let subgraph = Subgraph(graph: graph)
        let previous = Subgraph.current
        Subgraph.current = subgraph
        defer { Subgraph.current = previous }

        // As a generic caller reaches them: through the protocol.
        func resolve<C: ToolbarContent>(_ content: C) -> (list: _ToolbarItemList, outputs: _ToolbarOutputs) {
            let value = _GraphValue(Attribute(value: content))
            var list = _ToolbarItemList()
            C._makeContent(content: value, inputs: .invalid, resolved: &list)
            let outputs = C._makeToolbar(content: value, inputs: _ToolbarInputs(base: .invalid))
            return (list, outputs)
        }

        let (list, outputs) = resolve(Items())
        #expect(list.elements.map(\.placement) == [.navigation, .confirmationAction])
        #expect(outputs.items.elements.map(\.placement) == [.navigation, .confirmationAction])

        let (primList, primOutputs) = resolve(ToolbarItem(placement: .primaryAction) { Color.green })
        #expect(primList.elements.map(\.placement) == [.primaryAction])
        #expect(primOutputs.items.elements.map(\.placement) == [.primaryAction])

        let (emptyList, emptyOutputs) = resolve(TupleToolbarContent(()))
        #expect(emptyList.elements.isEmpty)
        #expect(emptyOutputs.items.elements.isEmpty)
    }
}
#endif
