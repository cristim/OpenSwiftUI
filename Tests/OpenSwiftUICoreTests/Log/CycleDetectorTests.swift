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
            // #expect cannot call a mutating function.
            var dispatched: [Bool] = []
            dispatched.append(detector.dispatch(label: "test"))
            dispatched.append(detector.dispatch(label: "test"))
            dispatched.append(detector.dispatch(label: "test"))
            #expect(dispatched == [true, true, false])
        }
    }

    @Test
    func valueCycleDetectorUsesCurrentGraphHost() {
        let host = GraphHost(data: .init())
        host.rootSubgraph.apply {
            var detector = ValueCycleDetector<Int>()
            var dispatched: [Bool] = []
            dispatched.append(detector.dispatch(value: 1, label: "test"))
            dispatched.append(detector.dispatch(value: 1, label: "test"))
            #expect(dispatched == [true, false])
        }
    }
}
