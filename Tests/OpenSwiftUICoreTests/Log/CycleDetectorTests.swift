//
//  CycleDetectorTests.swift
//  OpenSwiftUICoreTests

import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct CycleDetectorTests {
    @Test
    func updateCycleDetectorUsesCurrentGraphHost() {
        let host = GraphHost(data: .init())
        host.rootSubgraph.apply {
            var detector = UpdateCycleDetector()
            #expect(detector.dispatch(label: "test"))
            #expect(detector.dispatch(label: "test"))
            #expect(!detector.dispatch(label: "test"))
        }
    }

    @Test
    func valueCycleDetectorUsesCurrentGraphHost() {
        let host = GraphHost(data: .init())
        host.rootSubgraph.apply {
            var detector = ValueCycleDetector<Int>()
            #expect(detector.dispatch(value: 1, label: "test"))
            #expect(!detector.dispatch(value: 1, label: "test"))
        }
    }
}
