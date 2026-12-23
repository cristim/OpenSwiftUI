// Copyright (C) 2026 Lubos Dolezel

import OpenSwiftUICore
import Testing

struct AngularGradientTests {
    @Test
    func singleAngleSweepsOneTurn() {
        let gradient = AngularGradient(gradient: Gradient(colors: [.red, .blue]), center: .center, angle: .degrees(90))
        #expect(gradient.startAngle == .degrees(90))
        #expect(gradient.endAngle == .degrees(450))
    }

    @Test
    func effectAmounts() {
        #expect(_ContrastEffect(amount: 2).amount == 2)
        #expect(_ColorInvertEffect() == _ColorInvertEffect())
    }
}
