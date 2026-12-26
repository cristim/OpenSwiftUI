//
//  SymbolVariableValueModeTests.swift
//  OpenSwiftUITests

import OpenSwiftUI
import Testing

@available(OpenSwiftUI_v7_0, *)
struct SymbolVariableValueModeTests {
    @Test
    func environmentKeepsTheModeThatWasSet() {
        var environment = EnvironmentValues()
        #expect(environment.symbolVariableValueMode == nil)

        environment.symbolVariableValueMode = .draw
        #expect(environment.symbolVariableValueMode == .draw)
        #expect(environment.symbolVariableValueMode != .color)
    }
}
