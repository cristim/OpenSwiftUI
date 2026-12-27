//
//  SpringAnimationTests.swift
//  OpenSwiftUICoreTests

@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct SpringAnimationTests {
    // The response and damping that macOS 26.7.3 prints for the animation of each spring.
    @Test(arguments: [
        (Spring(response: 0.3, dampingRatio: 0.6), 0.3, 0.6),
        (Spring(response: 0.4, dampingRatio: 2), 0.39999999999999986, 1.9999999999999991),
        (Spring(duration: 0.5, bounce: 0), 0.5, 1),
        (Spring(duration: 0.7, bounce: 0.3), 0.7, 0.7),
        (Spring(duration: 0.7, bounce: -0.5), 0.7000000000000002, 2.0000000000000004),
        (Spring(mass: 1, stiffness: 100, damping: 10), 0.6283185307179586, 0.5),
        (Spring(mass: 2, stiffness: 100, damping: 10), 0.8885765876316731, 0.35355339059327373),
        (Spring(mass: 2, stiffness: 50, damping: 90, allowOverDamping: true), 1.256637061435916, 4.499999999999996),
    ])
    func animationOfSpring(spring: Spring, response: Double, dampingFraction: Double) throws {
        for blendDuration in [0, 0.25] {
            let animation = try #require(Animation.spring(spring, blendDuration: blendDuration).as(FluidSpringAnimation.self))
            #expect(animation.response.isApproximatelyEqual(to: response))
            #expect(animation.dampingFraction.isApproximatelyEqual(to: dampingFraction))
            #expect(animation.blendDuration == blendDuration)
        }
        #expect(Animation.spring(spring) == .spring(spring, blendDuration: 0))
    }
}
