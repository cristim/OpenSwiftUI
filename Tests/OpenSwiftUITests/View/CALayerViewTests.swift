//
//  CALayerViewTests.swift
//  OpenSwiftUITests

import OpenQuartzCoreShims
@testable import OpenSwiftUI
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct CALayerViewTests {
    private final class Layer: CALayer {}

    #if canImport(QuartzCore)
    @Test
    func updatesLayer() {
        var updated: [Layer] = []
        let view = _CALayerView(type: Layer.self) { updated.append($0) }
        #expect(updated.isEmpty)
        let layer = Layer()
        view.updatePlatformLayer(layer)
        view.updatePlatformLayer(layer)
        #expect(updated.count == 2)
        #expect(updated.allSatisfy { $0 === layer })
    }
    #endif

    @Test
    func defaultLayerType() {
        let view = _CALayerView { _ in }
        #expect(view.platformLayerType == CALayer.self)
    }

    @Test
    func contentIsPlatformLayer() {
        guard case let .platformLayer(factory) = _CALayerView(type: Layer.self, onUpdate: { _ in }).content() else {
            Issue.record("Expected a platform layer")
            return
        }
        #expect(factory.platformLayerType == Layer.self)
    }
}
