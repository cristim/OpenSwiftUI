// Copyright (C) 2026 Lubos Dolezel

import Foundation
@testable import OpenSwiftUICore
import Testing

@MainActor
struct ColorEffectTests {
    @Test
    func colorMultiplyResolvesItsColorInTheEnvironment() {
        let effect = _ColorMultiplyEffect(color: .primary)
        var light = EnvironmentValues()
        light.colorScheme = .light
        var dark = EnvironmentValues()
        dark.colorScheme = .dark

        for environment in [light, dark] {
            guard case let .filter(.colorMultiply(color)) = effect.resolve(in: environment).effectValue(size: .zero) else {
                Issue.record("Expected a color multiply filter")
                return
            }
            #expect(color == Color.primary.resolve(in: environment))
        }
        #expect(effect.resolve(in: light).color != effect.resolve(in: dark).color)
    }

    @Test
    func colorMultiplyAnimatesBetweenColors() {
        let environment = EnvironmentValues()
        var effect = _ColorMultiplyEffect(color: .red).resolve(in: environment)
        let blue = _ColorMultiplyEffect(color: .blue).resolve(in: environment)
        #expect(effect.animatableData != blue.animatableData)
        effect.animatableData = blue.animatableData
        #expect(effect.animatableData == blue.animatableData)
    }

    @Test
    func colorMultiplyComparesColors() {
        #expect(_ColorMultiplyEffect(color: .red) == _ColorMultiplyEffect(color: .red))
        #expect(_ColorMultiplyEffect(color: .red) != _ColorMultiplyEffect(color: .blue))
    }

    @Test
    func theViewFunctionsApplyTheEffects() {
        let multiplied: Any = Color.red.colorMultiply(.blue)
        let effect = (multiplied as? ModifiedContent<Color, _ColorMultiplyEffect>)?.modifier
        #expect(effect == _ColorMultiplyEffect(color: .blue))
        let mask: Any = Color.red.luminanceToAlpha()
        #expect(mask is ModifiedContent<Color, _LuminanceToAlphaEffect>)
    }

    @Test
    func luminanceToAlphaIsItsFilter() {
        guard case .filter(.luminanceToAlpha) = _LuminanceToAlphaEffect().effectValue(size: .zero) else {
            Issue.record("Expected a luminance to alpha filter")
            return
        }
    }
}
