//
//  ContainerShapeTests.swift
//  OpenSwiftUITests

import Foundation
import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct ContainerShapeTests {
    @Test
    func rectangleContainerShapeReplacesTheOuterRoundedOne() {
        let outer = RoundedRectangle(cornerRadius: 20)
        #expect(!fillsCorner(ContainerRelativeShape().containerShape(outer)))
        // Applied directly: without its own overload, containerShape(Rectangle()) would fall back to the
        // InsettableShape one.
        let inner = _ContainerRoundedRectangularShapeModifier(shape: Rectangle())
        #expect(fillsCorner(ContainerRelativeShape().modifier(inner).containerShape(outer)))
    }

    /// Whether everything drawn covers the point next to the top leading corner.
    private func fillsCorner<Content: View>(_ content: Content) -> Bool {
        let graph = ViewGraph(rootViewType: Content.self, requestedOutputs: [.displayList])
        graph.instantiateOutputs()
        graph.setRootView(content)
        graph.setProposedSize(CGSize(width: 100, height: 100))
        let drawn = contents(in: graph.displayList().0)
        #expect(drawn.count == 1)
        return drawn.allSatisfy { value in
            switch value {
            case .color: true
            case let .shape(path, _, _): path.contains(CGPoint(x: 1, y: 1))
            default: false
            }
        }
    }

    private func contents(in list: DisplayList) -> [DisplayList.Content.Value] {
        list.items.flatMap { item -> [DisplayList.Content.Value] in
            switch item.value {
            case let .content(content): [content.value]
            case let .effect(_, list): contents(in: list)
            case let .states(states): states.flatMap { contents(in: $0.1) }
            case .empty: []
            }
        }
    }
}
