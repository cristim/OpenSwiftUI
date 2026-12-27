// Copyright (C) 2026 Darling contributors

import OpenCoreGraphicsShims
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct OffsetEffectTests {
    @Test(arguments: [(LayoutDirection.leftToRight, 130), (.rightToLeft, 110)] as [(LayoutDirection, CGFloat)])
    func theLayoutDirectionMirrorsTheOffsetButNotThePosition(direction: LayoutDirection, x: CGFloat) {
        let effect = _OffsetEffect(offset: CGSize(width: 10, height: 25))
        #expect(effect.position(from: CGPoint(x: 120, y: 5), in: direction) == CGPoint(x: x, y: 30))
    }
}
