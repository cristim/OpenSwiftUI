// Copyright (C) 2026 Darling contributors
//
//  GlassTests.swift
//  OpenSwiftUICoreTests

import Foundation
@_spi(Private)
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@available(OpenSwiftUI_v7_0, *)
@available(visionOS, unavailable)
@Suite(.tags(.aigc))
struct GlassTests {
    @Test
    func regularGlassEqualsItself() {
        #expect(Glass.regular == .regular)
    }

    @Test
    func glassVariantsAndModifiersPreserveEqualityAndConfiguration() {
        #expect(Glass.clear == .clear)
        #expect(Glass.identity == .identity)
        #expect(Glass.regular != .clear)
        #expect(Glass.regular != .identity)
        #expect(Glass.clear != .identity)

        let sendableGlass: any Sendable = Glass.clear.tint(.blue).interactive()
        _ = sendableGlass

        let tinted = Glass.regular.tint(.blue)
        #expect(tinted.variant == .regular)
        #expect(tinted.tintColor == .blue)
        #expect(!tinted.isInteractive)
        #expect(tinted != .regular)
        #expect(tinted == Glass.regular.tint(.blue))
        #expect(Glass.regular.tint(.red) != Glass.regular.tint(.blue))
        #expect(tinted.tint(nil) == .regular)

        let interactive = Glass.clear.interactive()
        #expect(interactive.variant == .clear)
        #expect(interactive.tintColor == nil)
        #expect(interactive.isInteractive)
        #expect(interactive != .clear)
        #expect(interactive.interactive(false) == .clear)

        let combinedA = Glass.clear.tint(.red).interactive()
        let combinedB = Glass.clear.interactive(true).tint(.red)
        #expect(combinedA == combinedB)
        #expect(combinedA.variant == .clear)
        #expect(combinedA.tintColor == .red)
        #expect(combinedA.isInteractive)
        let reTinted = combinedA.tint(.green)
        #expect(reTinted.tintColor == .green)
        #expect(reTinted.isInteractive)
        #expect(combinedA.interactive(false).tintColor == .red)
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
            view as? ModifiedContent<Color, _BackgroundShapeModifier<GlassShapeStyle, RoundedRectangle>>
        )
        #expect(modified.content == .red)
        #expect(modified.modifier.style.glass == .regular)
        #expect(modified.modifier.style.material?.id == .regular)
        #expect(modified.modifier.shape.cornerSize == CGSize(width: 12, height: 12))
    }

    @Test
    func clearAndIdentityGlassEffectsMapToExpectedMaterials() throws {
        let clearGlass = Glass.clear.tint(.green).interactive()
        let clearView: Any = Color.blue.glassEffect(clearGlass)
        let clearModified = try #require(
            clearView as? ModifiedContent<Color, _BackgroundShapeModifier<GlassShapeStyle, DefaultGlassEffectShape>>
        )
        #expect(clearModified.content == .blue)
        #expect(clearModified.modifier.style.glass == clearGlass)
        #expect(clearModified.modifier.style.material?.id == .ultraThin)

        let identityView: Any = Color.green.glassEffect(.identity)
        let identityModified = try #require(
            identityView as? ModifiedContent<Color, _BackgroundShapeModifier<GlassShapeStyle, DefaultGlassEffectShape>>
        )
        #expect(identityModified.content == .green)
        #expect(identityModified.modifier.style.glass == .identity)
        #expect(identityModified.modifier.style.material == nil)
    }

    // GUESS, like the names themselves: stored like `interactive`, and drawn as the regular material.
    @Test
    func flexibleGlassAndTheRegularGlassVariant() {
        let flexible = Glass.regular.flexible(true)
        #expect(flexible != .regular)
        #expect(flexible.tint(.blue).interactive().isFlexible)
        #expect(flexible.flexible(false) == .regular)
        #expect(Material._glass(.regular).id == .regular)
    }

    @Test
    func theEffectUsesTheDefaultShape() {
        let view: Any = Color.red.glassEffect()
        #expect(view is ModifiedContent<Color, _BackgroundShapeModifier<GlassShapeStyle, DefaultGlassEffectShape>>)
    }
}
