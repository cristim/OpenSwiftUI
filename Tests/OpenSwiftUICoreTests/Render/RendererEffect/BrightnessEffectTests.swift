//
//  BrightnessEffectTests.swift
//  OpenSwiftUICoreTests

import Foundation
@_spi(Private) import OpenSwiftUICore
import Testing

@MainActor
@Suite
struct BrightnessEffectTests {
    @Test
    func effectCarriesTheAmount() {
        guard case let .filter(.brightness(amount)) = _BrightnessEffect(amount: 0.3).effectValue(size: .zero) else {
            Issue.record("Expected a brightness filter")
            return
        }
        #expect(amount == 0.3)
    }
}
