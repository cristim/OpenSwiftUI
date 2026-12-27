// Copyright (C) 2026 Darling contributors
//
//  GlassTests.swift
//  OpenSwiftUICoreTests

import Foundation
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct GlassTests {
    @Test
    func regularGlassEqualsItself() {
        #expect(Glass.regular == .regular)
    }

    @Test(arguments: [
        (CGRect(x: 0, y: 0, width: 100, height: 60), 30),
        (CGRect(x: 10, y: 20, width: 40, height: 90), 20),
    ] as [(CGRect, CGFloat)])
    func theDefaultShapeIsACapsule(rect: CGRect, radius: CGFloat) {
        #expect(DefaultGlassEffectShape().path(in: rect) == Path(roundedRect: rect, cornerRadius: radius))
    }

    @Test
    func theEffectPutsTheRegularMaterialInTheShapeBehindTheView() throws {
        let view: Any = Color.red.glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12))
        let modified = try #require(
            view as? ModifiedContent<Color, _BackgroundShapeModifier<Material, RoundedRectangle>>
        )
        #expect(modified.content == .red)
        #expect(modified.modifier.style.id == .regular)
        #expect(modified.modifier.shape.cornerSize == CGSize(width: 12, height: 12))
    }

    @Test
    func theEffectUsesTheDefaultShape() {
        let view: Any = Color.red.glassEffect()
        #expect(view is ModifiedContent<Color, _BackgroundShapeModifier<Material, DefaultGlassEffectShape>>)
    }
}
