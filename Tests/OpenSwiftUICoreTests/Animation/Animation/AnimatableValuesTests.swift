//
//  AnimatableValuesTests.swift
//  OpenSwiftUICoreTests

import OpenSwiftUICore
import Testing

struct AnimatableValuesTests {
    @Test
    @available(OpenSwiftUI_v7_0, *)
    func arithmeticWorksElementByElement() {
        let a = AnimatableValues(1.0, Float(2), AnimatablePair(3.0, 4.0))
        let b = AnimatableValues(10.0, Float(20), AnimatablePair(30.0, 40.0))
        #expect(a + b == AnimatableValues(11.0, Float(22), AnimatablePair(33.0, 44.0)))
        #expect(b - a == AnimatableValues(9.0, Float(18), AnimatablePair(27.0, 36.0)))
        #expect(a != AnimatableValues(1.0, Float(2), AnimatablePair(3.0, 5.0)))
        #expect(a.magnitudeSquared == 30)

        var scaled = a
        scaled.scale(by: 2)
        #expect(scaled == AnimatableValues(2.0, Float(4), AnimatablePair(6.0, 8.0)))
        #expect(a + .zero == a)
    }
}
