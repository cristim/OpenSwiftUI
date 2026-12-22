//
//  SymbolVariableValueModeTests.swift
//  OpenSwiftUICoreTests

import OpenSwiftUICore
import Testing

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
