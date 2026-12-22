//
//  GrayscaleEffectTests.swift
//  OpenSwiftUICoreTests

import Foundation
import OpenSwiftUICore
import Testing

@MainActor
@Suite
struct GrayscaleEffectTests {
    @Test
    func effectIsAGrayscaleFilterWithTheAmount() {
        let effect = _GrayscaleEffect(amount: 0.7)

        guard case let .filter(.grayscale(amount)) = effect.effectValue(size: .zero) else {
            Issue.record("Expected a grayscale filter")
            return
        }
        #expect(amount == 0.7)
    }

    @Test
    func animatableDataIsTheAmount() {
        var effect = _GrayscaleEffect(amount: 0.25)
        #expect(effect.animatableData == 0.25)

        effect.animatableData = 0.5
        #expect(effect == _GrayscaleEffect(amount: 0.5))
    }
}
