// Copyright (C) 2026 Lubos Dolezel

#if canImport(Darwin)
import Foundation
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly) @testable import OpenSwiftUICore
import Testing

@MainActor
struct AnchorTests {
    @Test
    func anAnchorIsReadInTheCoordinatesOfTheReader() {
        let graph = ViewGraph(rootViewType: EmptyView.self)
        graph.rootSubgraph.apply {
            let geometry = AnchorGeometry(
                position: Attribute(value: CGPoint(x: 110, y: 30)),
                size: Attribute(value: CGSize(width: 30, height: 20)),
                transform: Attribute(value: ViewTransform())
            )
            let reader = ViewTransform().withPosition(CGPoint(x: 60, y: 10))
            let bounds = Anchor<CGRect>.Source.bounds.prepare(geometry: geometry)
            #expect(bounds.convert(to: ViewTransform()) == CGRect(x: 110, y: 30, width: 30, height: 20))
            #expect(bounds.convert(to: reader) == CGRect(x: 50, y: 20, width: 30, height: 20))
        }
    }
}
#endif
