// Copyright (C) 2026 Darling contributors

import OpenCoreGraphicsShims
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct TransformEffectTests {
    private let transform = CGAffineTransform(a: 0.75, b: 0, c: 0, d: 2, tx: 10, ty: 25)

    @Test
    func theTransformIgnoresTheSizeOfTheView() {
        let effect = _TransformEffect(transform: transform)
        #expect(effect.effectValue(size: CGSize(width: 40, height: 20)) == ProjectionTransform(transform))
        #expect(effect.effectValue(size: .zero) == ProjectionTransform(transform))
    }

    @Test
    func equalityComparesTheTransforms() {
        #expect(_TransformEffect(transform: transform) == _TransformEffect(transform: transform))
        #expect(_TransformEffect(transform: transform) != _TransformEffect(transform: .identity))
    }

    // A 40 point wide view covers 0..<40: scaled to 30 points and moved by 10, it covers 10..<40 from the left, and
    // 0..<30 when the transform is mirrored.
    @Test(arguments: [(LayoutDirection.leftToRight, 10), (.rightToLeft, 0)] as [(LayoutDirection, CGFloat)])
    func theLayoutDirectionMirrorsTheTransform(direction: LayoutDirection, tx: CGFloat) {
        var origin = CGPoint.zero
        let effect = DefaultGeometryEffectProvider<_TransformEffect>.resolve(
            effect: _TransformEffect(transform: transform),
            origin: &origin,
            size: CGSize(width: 40, height: 20),
            layoutDirection: direction
        )
        guard case let .transform(.affine(resolved)) = effect else {
            Issue.record("Expected an affine transform")
            return
        }
        #expect(resolved == CGAffineTransform(a: 0.75, b: 0, c: 0, d: 2, tx: tx, ty: 25))
    }

    @Test
    func aTransformWithoutAnInverseIsIgnored() {
        var origin = CGPoint.zero
        let effect = DefaultGeometryEffectProvider<_TransformEffect>.resolve(
            effect: _TransformEffect(transform: CGAffineTransform(a: 0, b: 0, c: 0, d: 0, tx: 0, ty: 0)),
            origin: &origin,
            size: CGSize(width: 40, height: 20),
            layoutDirection: .leftToRight
        )
        guard case .identity = effect else {
            Issue.record("Expected the identity effect")
            return
        }
    }
}
