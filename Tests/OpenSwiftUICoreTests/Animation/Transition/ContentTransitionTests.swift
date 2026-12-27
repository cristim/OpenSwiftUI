//
//  ContentTransitionTests.swift
//  OpenSwiftUICoreTests

@_spi(Private)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct ContentTransitionTests {
    @Test
    func namedTransitionsDiffer() {
        let transitions: [ContentTransition] = [
            .default, .identity, .opacity, .interpolate,
            .numericText(countsDown: false), .numericText(countsDown: true),
        ]
        for (i, a) in transitions.enumerated() {
            for (j, b) in transitions.enumerated() {
                #expect((a == b) == (i == j), "\(i) \(j)")
            }
        }
    }

    @Test
    func environmentKeepsTransition() {
        var environment = EnvironmentValues()
        #expect(environment.contentTransition == .default)
        environment.contentTransition = .interpolate
        #expect(environment.contentTransition == .interpolate)
        #expect(environment.contentTransition != .identity)
        environment.contentTransition = .identity
        #expect(environment.contentTransition == .identity)
    }
}
