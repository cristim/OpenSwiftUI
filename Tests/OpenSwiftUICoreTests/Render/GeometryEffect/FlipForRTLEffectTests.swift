// Copyright (C) 2026 Lubos Dolezel

import Foundation
@testable import OpenSwiftUICore
import Testing

struct FlipForRTLEffectTests {
    @Test
    func mirroringKeepsTheBoundsAndSwapsTheSides() {
        let transform = MirrorEffect(isMirrored: true).effectValue(size: CGSize(width: 100, height: 40))
        #expect(CGPoint(x: 0, y: 5).applying(transform) == CGPoint(x: 100, y: 5))
        #expect(CGPoint(x: 100, y: 40).applying(transform) == CGPoint(x: 0, y: 40))
    }

    @Test
    func withoutMirroringNothingMoves() {
        let transform = MirrorEffect(isMirrored: false).effectValue(size: CGSize(width: 100, height: 40))
        #expect(transform.isIdentity)
    }

    // The effect is resolved with the layout direction that enables it, which mirrors the transform once more.
    @Test
    func aRightToLeftLayoutDoesNotUndoTheMirror() {
        var origin = CGPoint.zero
        let effect = DefaultGeometryEffectProvider<MirrorEffect>.resolve(
            effect: MirrorEffect(isMirrored: true),
            origin: &origin,
            size: CGSize(width: 100, height: 40),
            layoutDirection: .rightToLeft
        )
        guard case let .transform(.affine(transform)) = effect else {
            Issue.record("expected an affine transform")
            return
        }
        #expect(transform == CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 100, ty: 0))
    }
}
