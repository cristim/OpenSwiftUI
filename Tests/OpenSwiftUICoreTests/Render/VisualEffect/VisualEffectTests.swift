// Copyright (C) 2026 Darling contributors

import OpenCoreGraphicsShims
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct VisualEffectTests {
    private typealias OffsetData = AnimatablePair<EmptyAnimatableData, AnimatablePair<CGFloat, CGFloat>>

    @Test
    func offsetAnimatesBothDistances() throws {
        let data = try #require(EmptyVisualEffect().offset(x: 10, y: 25).animatableData as? OffsetData)
        #expect(data.second == CGSize(width: 10, height: 25).animatableData)
    }

    @Test
    func offsetDistancesDefaultToZero() throws {
        let data = try #require(EmptyVisualEffect().offset().animatableData as? OffsetData)
        #expect(data.second == .zero)
    }

    @Test
    func opacityAnimatesItsAmount() throws {
        let data = try #require(
            EmptyVisualEffect().opacity(0.25).animatableData as? AnimatablePair<EmptyAnimatableData, Double>
        )
        #expect(data.second == 0.25)
    }

    @Test
    func laterEffectsFollowEarlierOnes() throws {
        let data = try #require(
            EmptyVisualEffect().offset(x: 10, y: 25).opacity(0.5).animatableData as? AnimatablePair<OffsetData, Double>
        )
        #expect(data.first.second == CGSize(width: 10, height: 25).animatableData)
        #expect(data.second == 0.5)
    }

    @Test
    func modifiedContentWritesAnimatableDataToBothParts() {
        var content = ModifiedContent(
            content: _OffsetEffect(offset: .zero),
            modifier: _OpacityEffect(opacity: 1)
        )
        content.animatableData = .init(CGSize(width: 3, height: 4).animatableData, 0.5)
        #expect(content.content.offset == CGSize(width: 3, height: 4))
        #expect(content.modifier.opacity == 0.5)
    }
}
