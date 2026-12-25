//
//  EnvironmentWritingSceneModifierTests.swift
//  OpenSwiftUITests

import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUICore
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct EnvironmentWritingSceneModifierTests {
    private struct NumberKey: EnvironmentKey {
        static let defaultValue = 0
    }

    // Only the modifier changes here, not the environment around it.
    @Test
    func aValueThatChangesAloneIsWritten() {
        let data = GraphHost.Data()
        let current = Subgraph.current
        Subgraph.current = data.rootSubgraph
        defer { Subgraph.current = current }
        let modifier = Attribute(value: EnvironmentWritingSceneModifier<NumberKey>(value: 1))
        var inputs = data.inputs
        EnvironmentWritingSceneModifier<NumberKey>._makeInputs(modifier: _GraphValue(modifier), inputs: &inputs)
        let environment = inputs.environment
        #expect(environment.value[NumberKey.self] == 1)

        modifier.value = EnvironmentWritingSceneModifier<NumberKey>(value: 2)
        #expect(environment.value[NumberKey.self] == 2)
        withExtendedLifetime(data) {}
    }
}
